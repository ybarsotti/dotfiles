#!/usr/bin/env bash
# Checks that run-budget.sh speaks only for an open chain of this project that is over budget.
set -uo pipefail
HOOK="$(cd "$(dirname "$0")/.." && pwd)/executable_run-budget.sh"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
mkdir -p "$T/.claude/x-runs/r"
chain() { printf '# Workflow: chain\n\nProject: /p\nStarted: %s\n\n## Steps\n\n- [%s] pr | Open the PR |\n' "$1" "$2" >"$T/.claude/x-runs/r/chain.md"; }
fail=0
check() { # name, cwd, budget, expect yes|no
  out="$(echo "{\"cwd\":\"$2\"}" | HOME="$T" RUN_BUDGET_MINUTES="$3" bash "$HOOK")"
  got=no; [ -n "$out" ] && got=yes
  if [ "$got" = "$4" ]; then echo "ok: $1"; else echo "FAIL: $1"; fail=1; fi
}
old="$(date -u -v-5H +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d '-5 hours' +%Y-%m-%dT%H:%M:%SZ)"
chain "$old" " "
check "over budget, PR open step" /p 150 yes
check "other project" /q 150 no
check "within budget" /p 360 no
chain "$old" x
check "PR step done" /p 150 no
exit "$fail"
