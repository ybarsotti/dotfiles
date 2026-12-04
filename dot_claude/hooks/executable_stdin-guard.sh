#!/usr/bin/env bash
# stdin-guard.sh — a PreToolUse Bash hook. It refuses a command that reads the terminal and
# never ends: `cat > file` or `cat >> file` with no heredoc and no input. A worker once ran
# `cat > /tmp/x` and waited 39 minutes for input that no one sends. Write a file with the
# Write tool, a heredoc (`cat > f <<'EOF'`), or `printf ... > f`.
set -uo pipefail

payload="$(cat)"
command -v jq >/dev/null || exit 0
cmd="$(jq -r '.tool_input.command // empty' <<<"$payload")"
case "$cmd" in *'<<'*) exit 0 ;; esac

# `cat` with no argument as the first command of a segment, then an output redirect.
# `x | cat > f` reads the pipe and passes.
re='(^|[;&(]|'$'\n'')[[:space:]]*cat[[:space:]]*>'
if [[ "$cmd" =~ $re ]]; then
  jq -n --arg r "This command runs 'cat > file' with no input, so it waits for the terminal and never ends. Write the file with the Write tool, a heredoc (cat > f <<'EOF' ... EOF), or printf '...' > f." \
    '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
fi
exit 0
