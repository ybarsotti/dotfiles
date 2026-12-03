#!/usr/bin/env bash
# poll-guard.sh — a PreToolUse Bash hook. It refuses a foreground command that waits by polling:
# an `until` or `while` loop with `sleep`, `gh run watch`, or `gh pr checks --watch`. The turn
# stays blocked while such a loop runs. Orca wakes the session when a worker reports, and a
# background command wakes it when it exits. Escape: POLL_GUARD_OK=1 in the command.
set -uo pipefail

payload="$(cat)"
command -v jq >/dev/null || exit 0
[ "$(jq -r '.tool_input.run_in_background // false' <<<"$payload")" = true ] && exit 0
cmd="$(jq -r '.tool_input.command // empty' <<<"$payload")"
case "$cmd" in *POLL_GUARD_OK=1*) exit 0 ;; esac

if [[ "$cmd" =~ (^|[;&|[:space:]])(until|while)[[:space:]] && "$cmd" =~ (^|[;&|[:space:]])sleep[[:space:]] ]] \
  || [[ "$cmd" =~ gh(-axi)?[[:space:]]+run[[:space:]]+watch ]] \
  || [[ "$cmd" =~ gh(-axi)?[[:space:]]+pr[[:space:]]+checks.*--watch ]]; then
  jq -n --arg r "This command waits by polling in the foreground and blocks the turn. Use the Monitor tool for CI or other external state, or run it with run_in_background: true. Orca wakes this session when a worker reports. To run it anyway, add POLL_GUARD_OK=1." \
    '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
fi
exit 0
