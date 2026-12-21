#!/usr/bin/env bash
# dangerous-guard.sh — a PreToolUse Bash hook. It refuses a destructive command that no deny rule
# covers. The settings run in bypass mode, so this hook is the last check. It logs each block.
# Escape: DANGEROUS_OK=1 in the command, after the user approved it.
set -uo pipefail
payload="$(cat)"
command -v jq >/dev/null || exit 0
cmd="$(jq -r '.tool_input.command // empty' <<<"$payload")"
case "$cmd" in *DANGEROUS_OK=1*) exit 0 ;; esac
# A shell command must start in command position, so a commit message that mentions it does not match.
pre='(^|[;&|(])[[:space:]]*([A-Za-z_]+=[^[:space:]]+[[:space:]]+)*'
shell_re="${pre}(rm[[:space:]]+-[a-zA-Z]*r[a-zA-Z]*f|rm[[:space:]]+-[a-zA-Z]*f[a-zA-Z]*r|git[[:space:]]+reset[[:space:]]+--hard|git[[:space:]]+push[[:space:]].*--force([[:space:]]|\$)|git[[:space:]]+push[[:space:]]+-f|git[[:space:]]+clean[[:space:]]+-[a-z]*f)"
if grep -qE "$shell_re" <<<"$cmd" || grep -qE '(DROP|TRUNCATE)[[:space:]]+TABLE' <<<"$cmd"; then
  echo "$(date '+%Y-%m-%d %H:%M') | BLOCKED | $(pwd) | $cmd" >> ~/.claude/audit.log
  jq -n --arg r "This command is destructive and cannot be undone. Ask the user to approve it. After approval, run it again with DANGEROUS_OK=1 in the command." \
    '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
fi
exit 0
