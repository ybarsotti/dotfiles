#!/usr/bin/env bash
# pr-risk.sh — advisory risk note for the "PR is ready" message. It never authorizes a merge.
#
# Usage: pr-risk.sh <pr> --repo owner/name        (reads the changed paths from GitHub)
#        pr-risk.sh --paths FILE                   (one path per line; the tests use it)
#
# Output, one line:
#   RISK high: <path> (<why>), ...    a path touches CI, hooks, settings, install scripts,
#                                     migrations, auth, billing, secrets, lockfiles or infra
#   RISK unclassified: <reason>       the path list is empty or could not be read
#   RISK review: no high-risk path matched   other changes: the user decides
# The pattern list lives here, in the trusted checkout, never in the PR. A renamed or deleted
# file counts under both its old and its new path. The word "low" is never printed: a path
# list cannot prove that a change is safe.
set -euo pipefail

PR="" REPO="" PATHS=""
while [ $# -gt 0 ]; do
  case "$1" in
    --repo) REPO="${2:-}"; shift 2 ;;
    --paths) PATHS="${2:-}"; shift 2 ;;
    -*) printf 'pr-risk.sh: unknown argument: %s\n' "$1" >&2; exit 2 ;;
    *) PR="$1"; shift ;;
  esac
done

if [ -n "$PATHS" ]; then
  LIST=$(cat "$PATHS")
else
  [ -n "$PR" ] && [ -n "$REPO" ] || { echo "RISK unclassified: needs <pr> --repo owner/name"; exit 0; }
  LIST=$(gh api "repos/$REPO/pulls/$PR/files" --paginate \
    --jq '.[] | .filename, (.previous_filename // empty)' 2>/dev/null) \
    || { echo "RISK unclassified: could not read the changed files"; exit 0; }
fi
[ -n "$LIST" ] || { echo "RISK unclassified: no changed paths"; exit 0; }

HITS=$(awk '
  function hit(p, why) { if (!(p in seen)) { seen[p] = 1; out = out (out ? ", " : "") p " (" why ")" } }
  {
    p = $0; l = tolower($0)
    if (l ~ /(^|\/)\.github\//)                                   hit(p, "CI or repo config")
    else if (l ~ /(^|\/)hooks?(\/|\.json)|hooks\.json/)           hit(p, "hooks")
    else if (l ~ /(^|\/)(settings(\.local)?\.json|mcp_servers\.json|mcp-server\.yml)/) hit(p, "agent settings")
    else if (l ~ /(^|\/)\.chezmoiscripts\/|(^|\/)run_(once|onchange)_/) hit(p, "install scripts")
    else if (l ~ /(^|\/)(migrations?|alembic)\//)                 hit(p, "database migration")
    else if (l ~ /(auth|permission|rbac|acl|session|token|password|credential)/) hit(p, "auth or permissions")
    else if (l ~ /(billing|payment|invoice|stripe|subscription|checkout)/)       hit(p, "money")
    else if (l ~ /(^|\/)(\.env|secrets?)(\.|\/|$)|\.(pem|key)$/)  hit(p, "secrets")
    else if (l ~ /(^|\/)(package-lock\.json|pnpm-lock\.yaml|yarn\.lock|uv\.lock|poetry\.lock|bun\.lockb?|go\.sum|cargo\.lock|gemfile\.lock)$/) hit(p, "lockfile")
    else if (l ~ /(^|\/)(dockerfile|docker-compose[^\/]*\.ya?ml)$|\.tf$|(^|\/)(terraform|helm|k8s)\//) hit(p, "infra")
  }
  END { print out }' <<<"$LIST")

if [ -n "$HITS" ]; then echo "RISK high: $HITS"; else echo "RISK review: no high-risk path matched"; fi
