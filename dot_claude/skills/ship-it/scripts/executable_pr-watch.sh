#!/usr/bin/env bash
# pr-watch.sh — wakes an agent only when a pull request has something new. It calls no model.
#
# Usage:
#   pr-watch.sh <pr> [--repo owner/name] [--once] [--interval SECONDS] [--include-self]
#
# Run it in the background (the Monitor tool) so each printed line wakes the agent. Run it with
# --once from a scheduler: it prints only the new events and exits.
#
# One line per new event, printed once:
#   REVIEW <state> by <login> [<association>]
#   INLINE <path>:<line> by <login> [<association>] <url>
#   COMMENT by <login> [<association>] <url>
#   CHECK_FAILED <name> at <sha>    CONFLICT at <sha>    CHECKS_GREEN at <sha>
# A line never carries the text of a comment. Comment text is untrusted input from third parties,
# and a line reaches an agent as a notification. The agent reads the text from GitHub, as data.
# The script exits 0 after it prints PR_MERGED or PR_CLOSED.
#
# State lives in $PR_WATCH_STATE (default ~/.local/state/pr-watch): one file of event keys per PR.
# The first pass records the feedback that exists as already seen, so only later feedback wakes
# the agent. Failed checks and a conflict on the first pass are still reported.
# Comments and reviews written by the account that runs the script are skipped: the agent's own
# replies must not wake the agent. --include-self turns that off.
set -euo pipefail

die() { printf 'pr-watch.sh: %s\n' "$*" >&2; exit 2; }

PR="" REPO="" ONCE=0 INTERVAL=120 SELF=0
while [ $# -gt 0 ]; do
  case "$1" in
    --repo) REPO="${2:?}"; shift 2 ;;
    --once) ONCE=1; shift ;;
    --interval) INTERVAL="${2:?}"; shift 2 ;;
    --include-self) SELF=1; shift ;;
    -*) die "unknown flag $1" ;;
    *) PR="$1"; shift ;;
  esac
done
[ -n "$PR" ] || die "usage: pr-watch.sh <pr> [--repo owner/name] [--once] [--interval S]"
command -v gh >/dev/null && command -v jq >/dev/null || die "gh and jq are required"
[ -n "$REPO" ] || REPO=$(gh repo view --json nameWithOwner -q .nameWithOwner)

STATE_DIR="${PR_WATCH_STATE:-$HOME/.local/state/pr-watch}"
mkdir -p "$STATE_DIR"
KEY="${REPO//\//-}-${PR}"
SEEN="${STATE_DIR}/${KEY}.seen"
PIDFILE="${STATE_DIR}/${KEY}.pid"
ME=""
[ "$SELF" = 1 ] || ME=$(gh api user -q .login)

# One pass. Returns 10 when the PR is merged or closed, 1 when gh fails (the loop retries), else 0.
pass() {
  local view inline first=0 lines key text state
  view=$(gh pr view "$PR" -R "$REPO" --json state,headRefOid,mergeable,statusCheckRollup,reviews,comments,url) || return 1
  state=$(jq -r .state <<<"$view")
  if [ "$state" != "OPEN" ]; then
    printf 'PR #%s %s\n' "$PR" "$([ "$state" = MERGED ] && echo PR_MERGED || echo PR_CLOSED)"
    return 10
  fi
  inline=$(gh api "repos/${REPO}/pulls/${PR}/comments" --paginate | jq -s 'add // []') || return 1
  [ -f "$SEEN" ] || { : >"$SEEN"; first=1; }

  lines=$(jq -r --argjson inline "$inline" --arg me "$ME" '
    def own($l): $me != "" and $l == $me;
    . as $v | ($v.headRefOid[0:7]) as $sha | ($v.statusCheckRollup // []) as $c |
    ( ($v.reviews[]? | select(own(.author.login) | not)
        | select(.state != "COMMENTED" or (.body | length) > 0)
        | ["feedback", "r:\(.id)", "REVIEW \(.state) by \(.author.login) [\(.authorAssociation)]"]),
      ($v.comments[]? | select(own(.author.login) | not)
        | ["feedback", "i:\(.id)", "COMMENT by \(.author.login) [\(.authorAssociation)] \(.url)"]),
      ($inline[] | select(own(.user.login) | not)
        | ["feedback", "c:\(.id)", "INLINE \(.path):\(.line // .original_line // 0) by \(.user.login) [\(.author_association)] \(.html_url)"]),
      ($c[] | select((.conclusion // .state // "") | test("FAILURE|ERROR|TIMED_OUT|STARTUP_FAILURE|ACTION_REQUIRED"))
        | ["live", "f:\($v.headRefOid):\(.name // .context)", "CHECK_FAILED \(.name // .context) at \($sha)"]),
      (if $v.mergeable == "CONFLICTING" then ["live", "x:\($v.headRefOid)", "CONFLICT at \($sha)"] else empty end),
      (if ($c | length) > 0 and ($c | all((.conclusion // .state // "") | test("SUCCESS|NEUTRAL|SKIPPED")))
        then ["live", "g:\($v.headRefOid)", "CHECKS_GREEN at \($sha)"] else empty end)
    ) | @tsv' <<<"$view")

  local kind
  while IFS=$'\t' read -r kind key text; do
    [ -n "$key" ] || continue
    grep -qxF -- "$key" "$SEEN" && continue
    printf '%s\n' "$key" >>"$SEEN"
    # The first pass swallows old feedback, so the agent is not told what it already read.
    [ "$first" = 1 ] && [ "$kind" = feedback ] && continue
    printf 'PR #%s %s\n' "$PR" "$text"
  done <<<"$lines"
  return 0
}

if [ "$ONCE" = 1 ]; then
  rc=0; pass || rc=$?
  [ "$rc" = 10 ] && exit 0
  exit "$rc"
fi

echo $$ >"$PIDFILE"
trap 'rm -f "$PIDFILE"' EXIT
printf 'PR #%s WATCHING %s (pid %s, every %ss)\n' "$PR" "$REPO" "$$" "$INTERVAL"
while :; do
  rc=0; pass || rc=$?
  [ "$rc" = 10 ] && exit 0
  sleep "$INTERVAL"
done
