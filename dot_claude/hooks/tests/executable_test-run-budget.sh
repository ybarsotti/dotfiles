#!/usr/bin/env bash
# Checks that run-budget.sh speaks only for an open chain of this project that is over budget.
set -uo pipefail
HOOK="$(cd "$(dirname "$0")/.." && pwd)/executable_run-budget.sh"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
mkdir -p "$T/.claude/x-runs/r"
chain() { # started, pr mark, build log time (empty: no build yet)
  printf '# Workflow: chain\n\nProject: /p\nStarted: %s\n\n## Steps\n\n- [%s] pr | Open the PR |\n\n## Log\n\n- %s init chain. Next: build — Build. Left: 9.\n' "$1" "$2" "$1" >"$T/.claude/x-runs/r/chain.md"
  [ -n "${3:-}" ] && printf -- '- %s added build.1. Next: build — Build. Left: 9.\n' "$3" >>"$T/.claude/x-runs/r/chain.md"
  rm -f "$T/.claude/x-runs/r/timing.md"
}
fail=0
check() { # name, cwd, budget, expect yes|no
  out="$(echo "{\"cwd\":\"$2\"}" | HOME="$T" RUN_BUDGET_MINUTES="$3" bash "$HOOK")"
  got=no; [ -n "$out" ] && got=yes
  if [ "$got" = "$4" ]; then echo "ok: $1"; else echo "FAIL: $1"; fail=1; fi
}
old="$(date -u -v-5H +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d '-5 hours' +%Y-%m-%dT%H:%M:%SZ)"
recent="$(date -u -v-10M +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d '-10 minutes' +%Y-%m-%dT%H:%M:%SZ)"
chain "$old" " " "$old"
check "build over budget, PR open step" /p 150 yes
check "other project" /q 150 no
check "within budget" /p 360 no
chain "$old" x "$old"
check "PR step done" /p 150 no
chain "$old" " "
check "long plan, build not started" /p 150 no
chain "$old" " " "$recent"
check "long plan, build started 10 min ago" /p 150 no
chain "$old" " "
printf 'plan_started: %s\nbuild_started: %s\n' "$old" "$old" >"$T/.claude/x-runs/r/timing.md"
check "timing.md build_started over budget" /p 150 yes
printf 'build_started: %s\n' "$recent" >"$T/.claude/x-runs/r/timing.md"
check "timing.md build_started recent" /p 150 no
exit "$fail"
