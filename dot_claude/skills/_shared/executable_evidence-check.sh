#!/usr/bin/env bash
# evidence-check.sh — refuse "done" until each requirement of the plan has a passing proof at HEAD.
#
# Usage: evidence-check.sh <plan.md> <evidence.tsv> [--repo DIR] [--draft]
# --draft accepts a `qa` row with `not run: <url> did not answer`. Only /ship-it uses it.
#
# The plan's `## Evidence map` lists one id per requirement, rule and covered edge case, with
# its proof and its proof kind. evidence.tsv holds one line per proof: id, claim, proof,
# result, short SHA (tab-separated).
#
# The script runs each `test` and `command` proof itself, at HEAD, in the repository. An agent
# once could write `pass` for a proof that it never ran, and the check believed the file. Now
# the script writes the result of those rows into evidence.tsv, and keeps each output in
# proofs/<id>.log next to it. A test command that starts with pytest, jest, vitest or
# playwright runs through test-local. A bare pytest node id (`tests/a.py::test_b`) runs as
# pytest. The script never reuses an old result: the agent can write in the run folder, so a
# cache there could be forged. It refuses a dirty working tree, because the proofs must run
# on the code of HEAD.
#
# A `qa` or `review` line with the result `pass` cites a report file as its proof: a path that is
# absolute or relative to the folder of the TSV. A line of the report names the id with PASS or GO, and
# the report names the HEAD SHA (or an
# ancestor after which only docs/ changed). This proves that the report exists and belongs to
# this code. It does not prove that the report is true: a reviewer reads it.
#
# The agent writes the lines of the `qa` and `review` rows, and each `deferred by user: <quote>`
# line. Each of those lines needs the result `pass` or a deferral, at HEAD. A line for an id
# that is not in the map is an invented claim.
#
# Exit 0 when every id is proved. Exit 1 lists each gap. Exit 2 on bad input.
set -uo pipefail

die() { printf 'evidence-check.sh: %s\n' "$*" >&2; exit 2; }

[ $# -ge 2 ] || die "usage: evidence-check.sh <plan.md> <evidence.tsv> [--repo DIR]"
plan="$1" tsv="$2" repo="$PWD" draft=0
shift 2
while [ $# -gt 0 ]; do
  case "$1" in --repo) [ -n "${2:-}" ] || die "--repo needs a directory"; repo="$2"; shift 2 ;; --draft) draft=1; shift ;; *) die "unknown argument $1" ;; esac
done
[ -f "$plan" ] || die "no plan file $plan"
[ -f "$tsv" ] || die "no evidence file $tsv. Write the qa and review rows, or an empty file (ship-it/references/proofs.md)."
head_sha="$(git -C "$repo" rev-parse HEAD 2>/dev/null)" || die "$repo is not a git repository"
short="${head_sha:0:7}"
test_local="${TEST_LOCAL:-$HOME/.local/bin/test-local}"
dir="$(cd "$(dirname "$tsv")" && pwd)"
mkdir -p "$dir/proofs"
[ -z "$(git -C "$repo" status --porcelain)" ] \
  || die "$repo has uncommitted changes. Commit them first: the proofs run on the code of HEAD."
# A file marked assume-unchanged or skip-worktree hides its local edits from git status.
! git -C "$repo" ls-files -v | grep -qE '^([a-z]|S) ' \
  || die "$repo has files marked assume-unchanged or skip-worktree. Clear the flags: the proofs run on the code of HEAD."

# The data rows of the `## Evidence map` table: id, covers, proof, kind. Template rows start with "<".
map="$(awk '
  /^## / { inmap = ($0 ~ /^## Evidence map[[:space:]]*$/); next }
  inmap && /^\|/ {
    n = split($0, c, "|")
    for (i = 2; i <= 5; i++) gsub(/^[ \t`]+|[ \t`]+$/, "", c[i])
    id = c[2]
    if (id == "" || id == "id" || id ~ /^-+$/ || id ~ /^</) next
    print id "\t" c[3] "\t" c[4] "\t" tolower(c[5])
  }' "$plan")"
[ -n "$map" ] || die "$plan has no rows in ## Evidence map. Add the map before you claim the work is done."

# Turn a test proof into a command that runs through test-local.
test_command() {
  local p="$1" runner
  for runner in pytest jest vitest playwright; do
    if [[ "$p" =~ (^|&&|;)[[:space:]]*$runner([[:space:]]|$) ]]; then
      printf '%s' "$p" | sed -E "s#(^|&&|;)([[:space:]]*)$runner([[:space:]]|\$)#\1\2$test_local $runner\3#"
      return
    fi
  done
  case "$p" in
    *test-local*) printf '%s' "$p" ;;
    *::*|*.py) printf '%s pytest %s' "$test_local" "$p" ;;
    *) return 1 ;;
  esac
}

# Every reader of the file must see the same rows, so a short or long row is bad input.
awk -F'\t' 'NF && NF != 5 { exit 1 }' "$tsv" || die "$tsv has a row without 5 tab-separated fields"

dup="$(printf '%s\n' "$map" | cut -f1 | sort | uniq -d | tr '\n' ' ')"
[ -z "$dup" ] || die "the Evidence map repeats an id: $dup"

# A command that cannot fail proves nothing.
noop_re='^[[:space:]]*((/usr)?/bin/)?(true|:|exit[[:space:]]+0|(echo|printf)([[:space:]][^|&;]*)?)[[:space:];]*$'
# `;`, `||` and a single `&` can hide a failure from the exit code. Quoted text and redirects do not count.
hides_failure() {
  printf '%s' "$1" | sed -E "s/\\\\;//g; s/'[^']*'//g; s/\"[^\"]*\"//g; s/[0-9]?>&[0-9-]?//g; s/&>//g; s/&&//g" \
    | grep -qE ';|[|][|]|&'
}

# Print why the report $1 does not prove the id $2 for the code of HEAD. Print nothing when it does.
report_gap() {
  local proof="${1#\`}" id="$2" file sha
  proof="${proof%\`}"
  proof="${proof%%#*}"
  case "$proof" in /*) file="$proof" ;; *) file="$dir/$proof" ;; esac
  case "${file##*/}" in "${tsv##*/}"|chain.md|*.log|'') echo "cites no report file"; return ;; esac
  [ -s "$file" ] || { echo "the report $proof does not exist or is empty"; return; }
  grep -qw -- "$id" "$file" || { echo "the report $proof does not name $id"; return; }
  # A verdict is a whole table cell, or the word right after the id (`R-001: PASS`). Words
  # elsewhere on the line are prose and count for nothing.
  # Capture first: under pipefail, `! grep | grep -q` passes when the first grep gets SIGPIPE.
  local lines verdicts failure='(FAIL|FAILS|FAILED|FAILURE|NO-GO|SKIPPED|BLOCKED|NOT[ \t]*RUN)'
  lines="$(grep -w -- "$id" "$file")"
  verdicts="$(awk -v id="$id" -v neg="^$failure([^A-Z]|\$)" '
    /\|/ { n = split($0, c, "|"); for (i = 1; i <= n; i++) { v = toupper(c[i]); gsub(/[*`]/, "", v); gsub(/^[ \t]+|[ \t]+$/, "", v)
             if (v ~ /^(PASS|PASSED|GO)$/) print "PASS"; else if (v ~ neg) print "FAIL" }; next }
    { for (i = 1; i < NF; i++) { w = $i; gsub(/[*`:]/, "", w); if (w != id) continue
        v = toupper($(i + 1)); gsub(/[*`.,:;]/, "", v); if (v ~ /^(PASS|PASSED|GO)$/) print "PASS"; else if (v ~ neg) print "FAIL" } }' <<<"$lines")"
  # Failure fails closed: an upper-case failure word anywhere on a line of the id also counts.
  if grep -qx FAIL <<<"$verdicts" || grep -qE "\\b$failure\\b" <<<"$lines"; then
    echo "the report $proof marks $id as failed or not run"; return
  fi
  grep -qx PASS <<<"$verdicts" || { echo "the report $proof gives no PASS or GO verdict for $id"; return; }
  for sha in $(grep -ohE '\b[0-9a-f]{7,40}\b' "$file" | sort -u); do
    git -C "$repo" merge-base --is-ancestor "$sha" HEAD 2>/dev/null || continue
    [ -n "$(git -C "$repo" diff --name-only "$sha" HEAD -- . ':(exclude)docs')" ] || return 0
  done
  echo "the report $proof does not name the tested commit $short"
}

# One row for each id. A failed row may stay beside one user deferral.
twice="$(awk -F'\t' 'NF >= 5 && $1 != "id" { n[$1]++; if ($4 == "pass") p[$1]++; if ($4 ~ /^deferred by user: /) d[$1]++ }
  END { for (id in n) if (n[id] > 1 && !(n[id] == 2 && d[id] == 1 && !p[id])) print id ": two proof lines" }' "$tsv")"

# Stop before any rewrite: a rewrite would hide the duplicate from the next run.
[ -z "$twice" ] || { printf 'Evidence check failed for %s:\n%s\nKeep one row for each id.\n' "$plan" "$twice"; exit 1; }

ran="" # the lines that the script writes for the rows that it runs
while IFS=$'\t' read -r id covers proof kind; do
  [ "$kind" = test ] || [ "$kind" = command ] || continue
  [[ "$id" =~ ^[A-Za-z]+-[0-9]+$ ]] || die "Evidence map id '$id' is not like R-001: it names the log file"
  # A user deferral in evidence.tsv still covers a runnable row.
  awk -F'\t' -v id="$id" '$1 == id && $4 ~ /^deferred by user: .*[[:alnum:]]/ { f = 1 } END { exit !f }' "$tsv" && continue
  cmd="$proof"
  if [ "$kind" = test ]; then
    cmd="$(test_command "$proof")" || { ran+="$id"$'\t'"$covers"$'\t'"$proof"$'\t'"not run: the proof is not a test command"$'\t'"$short"$'\n'; continue; }
  fi
  if [[ "$cmd" =~ $noop_re || "$cmd" == *$'\n'* ]] || hides_failure "$cmd"; then
    ran+="$id"$'\t'"$covers"$'\t'"$proof"$'\t'"fail: the command cannot fail or can hide a failure (use only && between commands)"$'\t'"$short"$'\n'; continue
  fi
  log="$dir/proofs/$id.log"
  printf '$ %s\n' "$cmd" >"$log"
  if (cd "$repo" && bash -e -o pipefail -c "$cmd") >>"$log" 2>&1 </dev/null; then result=pass; else result="fail: exit $?, see proofs/$id.log"; fi
  ran+="$id"$'\t'"$covers"$'\t'"$proof"$'\t'"$result"$'\t'"$short"$'\n'
done <<<"$map"

# Replace the agent's lines of the rows that the script ran.
run_ids="$(printf '%s' "$ran" | cut -f1)"
{
  RUN_IDS="$run_ids" awk -F'\t' 'BEGIN { n = split(ENVIRON["RUN_IDS"], l, "\n"); for (i = 1; i <= n; i++) skip[l[i]] = 1 } !($1 in skip)' "$tsv"
  printf '%s' "$ran"
} >"$tsv.tmp" && mv "$tsv.tmp" "$tsv"

ids="$(printf '%s\n' "$map" | cut -f1)"
gaps="$(IDS="$ids" HEAD_SHA="$head_sha" DRAFT="$draft" MAP="$map" awk -F'\t' '
  BEGIN { n = split(ENVIRON["IDS"], list, "\n"); for (i = 1; i <= n; i++) want[list[i]] = 1
    m = split(ENVIRON["MAP"], rows_, "\n"); for (i = 1; i <= m; i++) { split(rows_[i], f, "\t"); kind[f[1]] = f[4] } }
  NF >= 5 && $1 != "id" { result[$1] = $4; sha[$1] = $5; seen[$1] = 1
 }
  END {
    head = ENVIRON["HEAD_SHA"]
    for (i = 1; i <= n; i++) {
      id = list[i]
      if (!(id in seen)) { print id ": no proof line"; continue }
      r = result[id]; s = sha[id]
      deferred = (r ~ /^deferred by user: .*[[:alnum:]]/)
      # A draft PR may carry QA that did not run. The id stays unproved.
      if (ENVIRON["DRAFT"] == 1 && kind[id] == "qa" && r ~ /^not run: .+ did not answer$/) continue
      if (r != "pass" && !deferred) { print id ": result is \"" r "\", not pass"; continue }
      if (!deferred && (length(s) < 7 || index(head, s) != 1)) print id ": proved at " s ", not at HEAD " substr(head, 1, 7)
    }
    for (id in seen) if (!(id in want)) print id ": not in the Evidence map (an invented claim)"
  }' "$tsv")"

while IFS=$'\t' read -r id _ _ kind; do
  [ "$kind" = test ] || [ "$kind" = command ] && continue
  cited="$(awk -F'\t' -v id="$id" '$1 == id && $4 == "pass" { print "p" $3 }' "$tsv" | tail -1)"
  [ -n "$cited" ] || continue
  cited="${cited#p}"
  gap="$(report_gap "$cited" "$id")"
  [ -z "$gap" ] || gaps+="${gaps:+$'\n'}$id: $gap"
done <<<"$map"

if [ -n "$gaps" ]; then
  printf 'Evidence check failed for %s at %s:\n' "$plan" "$short"
  printf '%s\n' "$gaps" | sed 's/^/  /'
  printf 'Run the missing proofs at HEAD and fix what fails. Do not say the work is done.\n'
  exit 1
fi
skipped="$(awk -F'\t' '$4 ~ /^not run: .+ did not answer$/ { print $1 }' "$tsv" | tr '\n' ' ')"
[ -z "$skipped" ] || printf 'NOT RUN, draft PR only: %s\n' "$skipped"
printf 'Evidence check passed: %s ids proved at %s. The script ran the test and command proofs itself.\n' \
  "$(printf '%s\n' "$ids" | wc -l | tr -d ' ')" "$short"
