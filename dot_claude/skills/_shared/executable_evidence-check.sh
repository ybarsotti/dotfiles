#!/usr/bin/env bash
# evidence-check.sh — refuse "done" until each requirement of the plan has a passing proof at HEAD.
#
# Usage: evidence-check.sh <plan.md> <evidence.tsv> [--repo DIR]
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
# The agent writes the lines of the `qa` and `review` rows, and each `deferred by user: <quote>`
# line. Each of those lines needs the result `pass` or a deferral, at HEAD. A line for an id
# that is not in the map is an invented claim.
#
# Exit 0 when every id is proved. Exit 1 lists each gap. Exit 2 on bad input.
set -uo pipefail

die() { printf 'evidence-check.sh: %s\n' "$*" >&2; exit 2; }

[ $# -ge 2 ] || die "usage: evidence-check.sh <plan.md> <evidence.tsv> [--repo DIR]"
plan="$1" tsv="$2" repo="$PWD"
[ "${3:-}" = "--repo" ] && repo="${4:-}"
[ -f "$plan" ] || die "no plan file $plan"
[ -f "$tsv" ] || die "no evidence file $tsv. Write the qa and review rows, or an empty file (pr-description/references/proofs.md)."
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

ran="" # the lines that the script writes for the rows that it runs
while IFS=$'\t' read -r id covers proof kind; do
  [ "$kind" = test ] || [ "$kind" = command ] || continue
  [[ "$id" =~ ^[A-Za-z]+-[0-9]+$ ]] || die "Evidence map id '$id' is not like R-001: it names the log file"
  # A user deferral in evidence.tsv still covers a runnable row.
  awk -F'\t' -v id="$id" '$1 == id && $4 ~ /^deferred by user: ./ { f = 1 } END { exit !f }' "$tsv" && continue
  cmd="$proof"
  if [ "$kind" = test ]; then
    cmd="$(test_command "$proof")" || { ran+="$id"$'\t'"$covers"$'\t'"$proof"$'\t'"not run: the proof is not a test command"$'\t'"$short"$'\n'; continue; }
  fi
  log="$dir/proofs/$id.log"
  printf '$ %s\n' "$cmd" >"$log"
  if (cd "$repo" && bash -c "$cmd") >>"$log" 2>&1 </dev/null; then result=pass; else result="fail: exit $?, see proofs/$id.log"; fi
  ran+="$id"$'\t'"$covers"$'\t'"$proof"$'\t'"$result"$'\t'"$short"$'\n'
done <<<"$map"

# Replace the agent's lines of the rows that the script ran.
run_ids="$(printf '%s' "$ran" | cut -f1)"
{
  RUN_IDS="$run_ids" awk -F'\t' 'BEGIN { n = split(ENVIRON["RUN_IDS"], l, "\n"); for (i = 1; i <= n; i++) skip[l[i]] = 1 } !($1 in skip)' "$tsv"
  printf '%s' "$ran"
} >"$tsv.tmp" && mv "$tsv.tmp" "$tsv"

ids="$(printf '%s\n' "$map" | cut -f1)"
gaps="$(IDS="$ids" HEAD_SHA="$head_sha" awk -F'\t' '
  BEGIN { n = split(ENVIRON["IDS"], list, "\n"); for (i = 1; i <= n; i++) want[list[i]] = 1 }
  NF >= 5 && $1 != "id" { result[$1] = $4; sha[$1] = $5; seen[$1] = 1 }
  END {
    head = ENVIRON["HEAD_SHA"]
    for (i = 1; i <= n; i++) {
      id = list[i]
      if (!(id in seen)) { print id ": no proof line"; continue }
      r = result[id]; s = sha[id]
      deferred = (r ~ /^deferred by user: ./)
      if (r != "pass" && !deferred) { print id ": result is \"" r "\", not pass"; continue }
      if (!deferred && (length(s) < 7 || index(head, s) != 1)) print id ": proved at " s ", not at HEAD " substr(head, 1, 7)
    }
    for (id in seen) if (!(id in want)) print id ": not in the Evidence map (an invented claim)"
  }' "$tsv")"

if [ -n "$gaps" ]; then
  printf 'Evidence check failed for %s at %s:\n' "$plan" "$short"
  printf '  %s\n' "$gaps"
  printf 'Run the missing proofs at HEAD and fix what fails. Do not say the work is done.\n'
  exit 1
fi
printf 'Evidence check passed: %s ids proved at %s. The script ran the test and command proofs itself.\n' \
  "$(printf '%s\n' "$ids" | wc -l | tr -d ' ')" "$short"
