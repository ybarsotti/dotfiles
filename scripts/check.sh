#!/usr/bin/env bash
# check.sh — the fast local check of this dotfiles repo. The Stop hook runs it; run it by hand too.
# It lints each changed shell file and runs the unit tests of the hooks and skills.
# It does not run the Docker tests: `just validate` and CI do that.
# Exit 0 means every check passed. Any other exit means a check failed.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1

fail=0
changed="$(git status --porcelain | awk '{print $NF}')"

# 1. shellcheck on each changed shell script.
sh_files="$(grep -E '\.sh$|/executable_[^/]+$' <<<"$changed" | while read -r f; do [ -f "$f" ] && head -1 "$f" | grep -qE '^#!.*(ba)?sh' && echo "$f"; done)"
if [ -n "$sh_files" ]; then
  # shellcheck disable=SC2086
  shellcheck $sh_files || { echo "check.sh: shellcheck failed" >&2; fail=1; }
fi

# 2. unit tests. Run them from the source tree: they resolve paths relative to it.
tests="$(ls dot_claude/hooks/tests/executable_test-*.sh \
  dot_claude/skills/_shared/tests/executable_test-*.sh \
  dot_claude/skills/deep-review/tests/executable_test-default-variant.sh \
  dot_claude/skills/pr-approved/tests/executable_test-retro.sh \
  dot_claude/skills/ship-it/tests/executable_test-pr-metrics.sh \
  dot_claude/skills/ship-it/tests/executable_test-pr-risk.sh 2>/dev/null)"
for t in $tests; do
  out="$(bash "$t" 2>&1)" || { echo "check.sh: FAILED $t" >&2; echo "$out" | tail -15 >&2; fail=1; }
done

[ "$fail" = 0 ] && echo "check.sh: all checks passed"
exit "$fail"
