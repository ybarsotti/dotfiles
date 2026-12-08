#!/usr/bin/env bash
# run-budget.sh — a UserPromptSubmit hook for Claude Code and Codex.
#
# A delegated run once worked 16 hours without opening a PR: each round added one more proof
# to collect. This hook finds the open chain of the current project. When its build started
# more than RUN_BUDGET_MINUTES ago (default 150) and its `pr` step is still open, it tells the
# agent on every turn, including each Codex goal continuation, to open the PR now.
#
# The budget counts from the start of the build, not of the run: a long plan is not late. The
# build start is `build_started:` in timing.md beside chain.md (after-approval.md, section 1),
# else the first Log line of chain.md that changes a `build` step. Before the build, the hook
# is silent. It reads the `Project:` line that workflow.sh writes in chain.md, and prints
# nothing when no run matches, so it costs nothing in other sessions.
set -uo pipefail

payload="$(cat)"
command -v jq >/dev/null || exit 0

# Only the session that coordinates the run opens the PR. A headless reviewer
# (`codex exec`, `claude -p`) or a worker (`claude --agent`) runs in the same folder, and the
# message once made seven deep-review reviewers try to open the PR instead of reviewing.
pid=$PPID
for _ in 1 2 3 4; do
  [ -n "$pid" ] && [ "$pid" -gt 1 ] 2>/dev/null || break
  args="$(ps -o args= -p "$pid" 2>/dev/null)"
  set -- $args  # word 1 is the program; match only a codex or claude process
  case "${1##*/}" in
    codex) [[ " $args " == *" exec "* ]] && exit 0 ;;
    claude) [[ " $args " =~ \ (-p|--print|--agent)\  ]] && exit 0 ;;
  esac
  pid="$(ps -o ppid= -p "$pid" 2>/dev/null | tr -d ' ')"
done
cwd="$(jq -r '.cwd // empty' <<<"$payload")"
[ -n "$cwd" ] || cwd="$PWD"
budget_m="${RUN_BUDGET_MINUTES:-150}"
now="$(date -u +%s)"

# Only chains touched in the last 2 days can be active.
find "$HOME/.claude" -maxdepth 3 -path '*-runs/*/chain.md' -mtime -2 2>/dev/null | while IFS= read -r chain; do
  grep -qE '^- \[ \] pr \|' "$chain" || continue
  project="$(sed -n 's/^Project: //p' "$chain" | head -1)"
  [ -n "$project" ] && [ "$cwd" = "$project" ] || continue
  started="$(sed -n 's/^build_started: *//p' "$(dirname "$chain")/timing.md" 2>/dev/null | head -1)"
  [ -n "$started" ] || started="$(sed -nE 's/^- ([0-9TZ:-]+) [a-z]+ build(\.[0-9]+)?[:. ].*/\1/p' "$chain" | head -1)"
  [ -n "$started" ] || continue  # the build has not started: planning time does not count
  start_s="$(date -j -u -f '%Y-%m-%dT%H:%M:%SZ' "$started" +%s 2>/dev/null \
    || date -u -d "$started" +%s 2>/dev/null)" || continue
  mins=$(( (now - start_s) / 60 ))
  [ "$mins" -ge "$budget_m" ] || continue
  # A PR on the branch, draft or not, ends the budget: the PR watch takes over from here.
  command -v gh >/dev/null && [ -n "$(cd "$cwd" && timeout 8 gh pr view --json url -q .url 2>/dev/null)" ] && continue
  age="$((mins / 60))h$(printf %02d $((mins % 60)))"
  text="Time budget exceeded: the build of the run in $(dirname "$chain") started ${age} ago and has no PR. The budget is ${budget_m} minutes. Start no QA, review round or gate that the user did not ask for. When the user's message asks for QA, a test, a validation, a review or a fix, do it in full: the user's request always wins over this budget. Open the PR through /ship-it with the evidence you have. List every missing proof and every unfixed P2 or P3 under ## Open in the PR body. Open it as a draft only when a P0 or P1 finding is still open. When a repository hook or gate refuses the push or the PR, do only the minimum that it requires (one review of HEAD, the records that it names), then retry. When it still refuses, open the PR as a draft and record the gate under ## Open. The budget never excuses an unopened PR: end the turn only with the PR URL."
  jq -n --arg t "$text" '{hookSpecificOutput: {hookEventName: "UserPromptSubmit", additionalContext: $t}}'
  break
done
exit 0
