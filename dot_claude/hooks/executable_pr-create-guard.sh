#!/usr/bin/env bash
# pr-create-guard.sh — a PreToolUse Bash hook. It refuses `gh pr create`: a pull request opens only
# through /ship-it, which runs the build chain first. The ship-it skill sets SHIP_IT=1 in its own command.
set -uo pipefail
payload="$(cat)"
command -v jq >/dev/null || exit 0
cmd="$(jq -r '.tool_input.command // empty' <<<"$payload")"
case "$cmd" in *SHIP_IT=1*) exit 0 ;; esac
# The command must start there: a commit message that mentions the text must not match.
re='(^|[;&|(])[[:space:]]*([A-Za-z_]+=[^[:space:]]+[[:space:]]+)*gh(-axi)?[[:space:]]+pr[[:space:]]+create'
if [[ "$cmd" =~ $re ]]; then
  jq -n --arg r "A pull request opens only through /ship-it. It checks the code review, QA and design parity first. Run /ship-it. The skill adds SHIP_IT=1 to its own command." \
    '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
fi
exit 0
