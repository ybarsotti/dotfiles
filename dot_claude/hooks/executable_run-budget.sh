#!/usr/bin/env bash
# run-budget.sh — a UserPromptSubmit hook for Claude Code and Codex.
#
# A delegated run once worked 16 hours without opening a PR: each round added one more proof
# to collect. This hook finds the open chain of the current project. When the chain started
# more than RUN_BUDGET_MINUTES ago (default 150) and its `pr` step is still open, it tells the
# agent on every turn, including each Codex goal continuation, to open the PR now.
#
# It reads the `Started:` and `Project:` lines that workflow.sh writes in chain.md. It prints
# nothing when no run matches, so it costs nothing in other sessions.
set -uo pipefail

payload="$(cat)"
command -v jq >/dev/null || exit 0
cwd="$(jq -r '.cwd // empty' <<<"$payload")"
[ -n "$cwd" ] || cwd="$PWD"
budget_m="${RUN_BUDGET_MINUTES:-150}"
now="$(date -u +%s)"

# Only chains touched in the last 2 days can be active.
find "$HOME/.claude" -maxdepth 3 -path '*-runs/*/chain.md' -mtime -2 2>/dev/null | while IFS= read -r chain; do
  grep -qE '^- \[ \] pr \|' "$chain" || continue
  project="$(sed -n 's/^Project: //p' "$chain" | head -1)"
  [ -n "$project" ] && [ "$cwd" = "$project" ] || continue
  started="$(sed -n 's/^Started: //p' "$chain" | head -1)"
  start_s="$(date -j -u -f '%Y-%m-%dT%H:%M:%SZ' "$started" +%s 2>/dev/null \
    || date -u -d "$started" +%s 2>/dev/null)" || continue
  mins=$(( (now - start_s) / 60 ))
  [ "$mins" -ge "$budget_m" ] || continue
  age="$((mins / 60))h$(printf %02d $((mins % 60)))"
  text="Time budget exceeded: the run in $(dirname "$chain") started ${age} ago and has no PR. The budget is ${budget_m} minutes. Stop new QA, new review rounds and new gates now. Open the PR through /ship-it with the evidence you have. List every missing proof and every unfixed P2 or P3 under ## Open in the PR body. Open it as a draft only when a P0 or P1 finding is still open. When a repository gate refuses the PR, record the gate under ## Open and tell the user in one message. Do not wait for anything else."
  jq -n --arg t "$text" '{hookSpecificOutput: {hookEventName: "UserPromptSubmit", additionalContext: $t}}'
  break
done
exit 0
