#!/usr/bin/env bash
# gitnexus-hook.sh — give the agent GitNexus results without waiting for it to ask.
#
# The agent rarely calls the GitNexus MCP tools on its own, so this hook runs them:
#   - PreToolUse Bash `git commit`: run detect-changes on the staged diff and add the changed
#     symbols, the affected flows and the risk level to the context.
#   - Every other event: run the hook that ships with the installed gitnexus. On PreToolUse it
#     adds graph context to Grep, Glob and Bash searches. On PostToolUse it flags a stale index.
#
# The hook acts only inside a repository with a .gitnexus index. It never blocks: it exits 0.
set -uo pipefail

payload="$(cat)"
bin="$(command -v gitnexus)" || exit 0
command -v jq >/dev/null || exit 0

cwd="$(jq -r '.cwd // empty' <<<"$payload")"
root="$(git -C "${cwd:-.}" rev-parse --show-toplevel 2>/dev/null)" || exit 0
[ -d "$root/.gitnexus" ] || exit 0

event="$(jq -r '.hook_event_name // empty' <<<"$payload")"
cmd="$(jq -r '.tool_input.command // empty' <<<"$payload")"

commit_re='(^|[;&|][[:space:]]*)git([[:space:]]+-C[[:space:]]+[^[:space:]]+)?[[:space:]]+commit'
if [ "$event" = PreToolUse ] && [[ "$cmd" =~ $commit_re ]]; then
  # Several repositories are indexed, so name this one. The CLI fails without --repo.
  report="$(timeout 15 "$bin" detect-changes --repo "$root" --scope staged 2>/dev/null | head -c 3000)"
  case "$report" in ""|"No changes detected."*) exit 0 ;; esac
  jq -n --arg r "GitNexus detect-changes on the staged diff (check the blast radius before you commit):
$report" '{hookSpecificOutput: {hookEventName: "PreToolUse", additionalContext: $r}}'
  exit 0
fi

# The package root holds hooks/claude/gitnexus-hook.cjs. The bin links to dist/cli/index.js.
pkg="$(cd "$(dirname "$(readlink -f "$bin")")/../.." && pwd)"
hook="$pkg/hooks/claude/gitnexus-hook.cjs"
[ -f "$hook" ] || exit 0
printf '%s' "$payload" | node "$hook" || true
exit 0
