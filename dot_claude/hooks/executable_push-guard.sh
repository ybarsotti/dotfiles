#!/usr/bin/env bash
# push-guard.sh — a PreToolUse Bash hook that stops two kinds of `git push` that cost a full CI run.
#
#   1. Migration conflict. The branch adds a migration in a folder where the base branch added
#      another migration since the branch point. After the merge, the app has two leaf
#      migrations, and the PR needs a repair commit and another CI run.
#   2. Docs-only push while CI runs. The push holds only evidence and docs (.fbworkflow/, *.md).
#      It cancels the CI run of the branch and starts it again.
#
# Escape: put PUSH_GUARD_OK=1 in the command. The hook never blocks on its own failure: when git,
# gh or the network fails, it lets the push run.
set -uo pipefail

payload="$(cat)"
command -v jq >/dev/null || exit 0
cmd="$(jq -r '.tool_input.command // empty' <<<"$payload")"
push_re='(^|[;&|][[:space:]]*)git([[:space:]]+-C[[:space:]]+[^[:space:]]+)?[[:space:]]+push([[:space:]]|$)'
[[ "$cmd" =~ $push_re ]] || exit 0
case "$cmd" in *PUSH_GUARD_OK=1*|*--delete*|*--tags*) exit 0 ;; esac

dir="$(jq -r '.cwd // empty' <<<"$payload")"
[[ "$cmd" =~ git[[:space:]]+-C[[:space:]]+([^[:space:]]+) ]] && dir="${BASH_REMATCH[1]/#\~/$HOME}"
root="$(git -C "${dir:-.}" rev-parse --show-toplevel 2>/dev/null)" || exit 0
cd "$root" || exit 0
branch="$(git symbolic-ref -q --short HEAD)" || exit 0

deny() {
  jq -n --arg r "$1 To push anyway, add PUSH_GUARD_OK=1 to the command." \
    '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
  exit 0
}

# The PR base, else the default branch of origin.
base=""
command -v gh >/dev/null && base="$(timeout 10 gh pr view "$branch" --json baseRefName --jq .baseRefName 2>/dev/null)"
[ -n "$base" ] || base="$(git symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null)" && base="${base#origin/}"
[ -n "$base" ] && [ "$base" != "$branch" ] || exit 0

# 1. Migration conflict.
timeout 20 git fetch -q origin "$base" 2>/dev/null
if mb="$(git merge-base HEAD "origin/$base" 2>/dev/null)"; then
  conflicts=""
  while IFS= read -r mine; do
    [ -n "$mine" ] || continue
    theirs="$(git diff --name-only --diff-filter=A "$mb" "origin/$base" -- "$(dirname "$mine")" \
      | grep -E '/[0-9]{4}_[^/]+\.py$' | head -3)"
    [ -z "$theirs" ] || conflicts+="  yours: $mine"$'\n'"  base:  ${theirs//$'\n'/, }"$'\n'
  done < <(git diff --name-only --diff-filter=A "$mb" HEAD | grep -E '/migrations/[0-9]{4}_[^/]+\.py$')
  [ -z "$conflicts" ] || deny "origin/$base added migrations in the same folder since this branch started. After the merge the app has two leaf migrations:
$conflicts
Rebase on origin/$base. Delete your migration and generate it again on top of the base. Run the focused tests. Then push the code and its evidence together, in one push."
fi

# 2. Docs-only push while CI runs for the branch.
upstream="$(git rev-parse -q --verify '@{u}' 2>/dev/null)" || exit 0
files="$(git diff --name-only "$upstream" HEAD)"
[ -n "$files" ] || exit 0
grep -qvE '^\.fbworkflow/|\.md$' <<<"$files" && exit 0
command -v gh >/dev/null || exit 0
running="$(timeout 10 gh run list -b "$branch" -L 20 --json status \
  --jq '[.[] | select(.status != "completed")] | length' 2>/dev/null)"
[ "${running:-0}" -gt 0 ] && deny "CI still runs for $branch, and this push changes only evidence and docs. It would cancel the run and start it again. Commit the evidence with the code it proves and push once per round. When the code is already pushed, wait until CI finishes, then push the evidence."
exit 0
