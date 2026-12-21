#!/usr/bin/env bash
# test-run-guard.sh — a PreToolUse Bash hook. Several agent sessions share this Mac, so a test
# runner starts only through ~/.local/bin/test-local, which queues the run in a shared slot.
# It refuses pytest, jest, vitest and `playwright test` outside test-local. Escape: TEST_LOCAL_OK=1.
set -uo pipefail
payload="$(cat)"
command -v jq >/dev/null || exit 0
cmd="$(jq -r '.tool_input.command // empty' <<<"$payload")"
case "$cmd" in *TEST_LOCAL_OK=1*|*test-local*) exit 0 ;; esac
start_re='(^|[;&|(])[[:space:]]*(pytest|jest|vitest)([[:space:]]|$)'
if [[ "$cmd" =~ $start_re ]] \
  || [[ "$cmd" =~ (^|[;&|[:space:]])(npx|pnpx|bunx|uv[[:space:]]+run|python[0-9.]*[[:space:]]+-m)[[:space:]]+(pytest|jest|vitest) ]] \
  || [[ "$cmd" =~ playwright[[:space:]]+test ]]; then
  jq -n --arg r "Run focused tests through ~/.local/bin/test-local, from the package directory. It queues the run in one of two shared slots. Leave full suites to CI. To run it anyway, add TEST_LOCAL_OK=1." \
    '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
fi
exit 0
