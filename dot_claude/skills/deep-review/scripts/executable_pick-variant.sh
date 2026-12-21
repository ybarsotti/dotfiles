#!/usr/bin/env bash
# pick-variant.sh <scope> [prior-run-dir] — prints the variant that dispatch.sh uses when the
# user names none: `default` (the full panel) or `single` (one reviewer).
#
# Why: one run of each on a real PR showed that one reviewer missed most of what the panel found
# (4 real problems against 20, and the only serious one), at 4 times the tokens. So the first
# review of a large or risky change gets the panel. A small change, and the re-check of a fix
# (a run with --prior), gets one reviewer. A failed diff command stops with an error.
#
# Panel when the diff has 300 changed lines or more, 10 files or more, or one risky path.
# Override the numbers with DEEP_REVIEW_PANEL_LINES and DEEP_REVIEW_PANEL_FILES.
set -uo pipefail

scope="${1:-main...HEAD}"
prior="${2:-}"
max_lines="${DEEP_REVIEW_PANEL_LINES:-300}"
max_files="${DEEP_REVIEW_PANEL_FILES:-10}"
# A risky word must be a whole part of a path or file name: auth-service.ts, 2026_add_permissions.sql.
risky='(^|[/_.-])(migrations?|auth|authn|authz|authentication|authorization|permissions?|roles?|billing|payments?|invoices?|security|secrets?|webhooks?|integrations?)([/_.-]|$)|^\.github/workflows/'

pick() { echo "$1"; echo "pick-variant: $1 ($2)" >&2; exit 0; }

[ -n "$prior" ] && pick single "re-check of a fix"

fail() { echo "pick-variant: $1" >&2; exit 1; }
case "$scope" in
  file:*)
    f="${scope#file:}"
    files="$f"
    lines="$(git diff --numstat main...HEAD -- "$f" 2>/dev/null | awk '{ if ($1 != "-") s += $1 + $2 } END { print s + 0 }')"
    [ "$lines" -gt 0 ] || lines="$(wc -l < "$f" 2>/dev/null || echo 0)" ;;
  PR-*)
    files="$(gh pr diff "${scope#PR-}" --name-only 2>/dev/null)" || fail "gh pr diff failed for $scope"
    lines="$(gh pr view "${scope#PR-}" --json additions,deletions -q '.additions + .deletions' 2>/dev/null)" || fail "gh pr view failed for $scope" ;;
  *)
    files="$(git diff --name-only "$scope" 2>/dev/null)" || fail "git diff failed for $scope"
    lines="$(git diff --numstat "$scope" 2>/dev/null | awk '{ if ($1 != "-") s += $1 + $2 } END { print s + 0 }')" ;;
esac

n_files="$(grep -c . <<<"${files:-}")"
[ "${lines:-0}" -ge "$max_lines" ] && pick default "$lines changed lines"
[ "$n_files" -ge "$max_files" ] && pick default "$n_files files"
grep -qE "$risky" <<<"${files:-}" && pick default "risky path"
pick single "small change: $lines lines, $n_files files"
