#!/usr/bin/env bash
# evidence-check.sh — refuse "done" until each requirement of the plan has a passing proof at HEAD.
#
# Usage: evidence-check.sh <plan.md> <evidence.tsv> [--repo DIR]
#
# The plan's `## Evidence map` lists one id per requirement, rule and covered edge case.
# evidence.tsv holds one line per proof: id, claim, proof, result, short SHA (tab-separated).
# Each id of the map needs a line whose result is `pass`, or `deferred by user: <quote>`, and
# whose SHA is HEAD. A line for an id that is not in the map is an invented claim.
#
# Exit 0 when every id is proved. Exit 1 lists each gap. Exit 2 on bad input.
set -uo pipefail

die() { printf 'evidence-check.sh: %s\n' "$*" >&2; exit 2; }

[ $# -ge 2 ] || die "usage: evidence-check.sh <plan.md> <evidence.tsv> [--repo DIR]"
plan="$1" tsv="$2" repo="$PWD"
[ "${3:-}" = "--repo" ] && repo="${4:-}"
[ -f "$plan" ] || die "no plan file $plan"
[ -f "$tsv" ] || die "no evidence file $tsv. Run each proof at HEAD and write it (pr-description/references/proofs.md)."
head_sha="$(git -C "$repo" rev-parse HEAD 2>/dev/null)" || die "$repo is not a git repository"

# The first cell of each data row of the `## Evidence map` table. Template rows start with "<".
ids="$(awk '
  /^## / { inmap = ($0 ~ /^## Evidence map[[:space:]]*$/); next }
  inmap && /^\|/ {
    split($0, c, "|"); id = c[2]; gsub(/^[ \t`]+|[ \t`]+$/, "", id)
    if (id == "" || id == "id" || id ~ /^-+$/ || id ~ /^</) next
    print id
  }' "$plan")"
[ -n "$ids" ] || die "$plan has no rows in ## Evidence map. Add the map before you claim the work is done."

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
  printf 'Evidence check failed for %s at %s:\n' "$plan" "${head_sha:0:7}"
  printf '  %s\n' "$gaps"
  printf 'Run the missing proofs at HEAD and fix what fails. Do not say the work is done.\n'
  exit 1
fi
printf 'Evidence check passed: %s ids proved at %s.\n' "$(printf '%s\n' "$ids" | wc -l | tr -d ' ')" "${head_sha:0:7}"
