#!/usr/bin/env bash
# mermaid-guard.sh — a PreToolUse Bash hook. It stops `gh pr create` and `gh pr edit` when the
# body file holds a Mermaid block that does not parse, because GitHub then shows a broken diagram.
# It checks `--body-file <path>` (or `-F <path>`) only. Escape: MERMAID_GUARD_OK=1 in the command.
set -uo pipefail

payload="$(cat)"
command -v jq >/dev/null || exit 0
cmd="$(jq -r '.tool_input.command // empty' <<<"$payload")"
[[ "$cmd" =~ gh(-axi)?[[:space:]]+pr[[:space:]]+(create|edit) ]] || exit 0
case "$cmd" in *MERMAID_GUARD_OK=1*) exit 0 ;; esac
[[ "$cmd" =~ (--body-file|-F)[[:space:]=]+\"?([^\"[:space:]]+) ]] || exit 0
body="${BASH_REMATCH[2]}"
body="${body/#\~/$HOME}"
body="${body//\$HOME/$HOME}"
# The hook sees shell variables unexpanded. pr-description passes "$RUN_DIR/pr-body.md": use the
# newest PR run folder for it.
# shellcheck disable=SC2016  # the literal text "$RUN_DIR" is what the hook looks for
if [[ "$body" == *'$RUN_DIR'* || "$body" == *'${RUN_DIR}'* ]]; then
  # shellcheck disable=SC2012  # run folder names are timestamps
  run="$(ls -td "$HOME"/.claude/pr-runs/*/ 2>/dev/null | head -1)"
  [ -n "$run" ] || exit 0
  body="${body//\$\{RUN_DIR\}/${run%/}}"
  body="${body//\$RUN_DIR/${run%/}}"
fi
[[ "$body" == *'$'* ]] && exit 0
case "$body" in /*) ;; *) body="$(jq -r '.cwd // "."' <<<"$payload")/$body" ;; esac
[ -f "$body" ] || exit 0

check="$HOME/.claude/skills/_shared/check-mermaid.sh"
[ -x "$check" ] || exit 0
if ! err="$("$check" "$body" 2>&1)"; then
  jq -n --arg r "$err
Fix the diagram in $body, then run the command again. To open it anyway, add MERMAID_GUARD_OK=1." \
    '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
fi
exit 0
