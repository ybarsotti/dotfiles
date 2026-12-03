#!/usr/bin/env bash
# Tests for poll-guard.sh. Run: bash test-poll-guard.sh
set -uo pipefail
hook="$(cd "$(dirname "$0")/.." && pwd)/executable_poll-guard.sh"
[ -f "$hook" ] || hook="$HOME/.claude/hooks/poll-guard.sh"
pass=0 fail=0
check() { # want json
  local got=allow
  printf '%s' "$2" | bash "$hook" | grep -q deny && got=deny
  if [ "$got" = "$1" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL want $1: $2"; fi
}
check deny '{"tool_input":{"command":"until orca orchestration check --run x | grep done; do sleep 30; done"}}'
check deny '{"tool_input":{"command":"while true; do gh pr checks 1; sleep 60; done"}}'
check deny '{"tool_input":{"command":"gh run watch 123"}}'
check deny '{"tool_input":{"command":"gh pr checks 12 --watch"}}'
check allow '{"tool_input":{"command":"until x; do sleep 5; done","run_in_background":true}}'
check allow '{"tool_input":{"command":"while read l; do echo $l; done < f"}}'
check allow '{"tool_input":{"command":"sleep 2 && curl x"}}'
check allow '{"tool_input":{"command":"POLL_GUARD_OK=1 gh run watch 1"}}'
echo "$pass passed, $fail failed"
[ "$fail" = 0 ]
