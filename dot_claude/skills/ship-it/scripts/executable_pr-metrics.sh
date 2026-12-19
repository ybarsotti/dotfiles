#!/usr/bin/env bash
# pr-metrics.sh — read-only report on a small sample of merged pull requests of one repo.
#
# Usage: pr-metrics.sh --repo owner/name [--limit N] [--input FILE]
#
# Per PR: changed lines, hours from open to merge, hours from open to the first submitted
# human review. A PR without a human review prints "n/a". The clock starts at creation, so a
# PR that waited as a draft counts that time. Bot reviews (login ends in "[bot]") and reviews
# by the PR author do not count.
# CI history, rework and rankings are out of scope: a check rollup hides a red run that a
# rerun turned green, and commits after a review request mix planned work with fixes.
# --input reads the JSON of `gh pr list --json ...` from a file. The tests use it.
set -euo pipefail

die() { printf 'pr-metrics.sh: %s\n' "$*" >&2; exit 2; }
command -v jq >/dev/null 2>&1 || die "jq is required"

REPO="" LIMIT=20 INPUT=""
while [ $# -gt 0 ]; do
  case "$1" in
    --repo) REPO="${2:-}"; shift 2 ;;
    --limit) LIMIT="${2:-}"; shift 2 ;;
    --input) INPUT="${2:-}"; shift 2 ;;
    *) die "unknown argument: $1" ;;
  esac
done
case "$LIMIT" in ''|*[!0-9]*) die "--limit needs a number" ;; esac

if [ -n "$INPUT" ]; then
  DATA=$(cat "$INPUT")
else
  [ -n "$REPO" ] || die "--repo owner/name is required"
  command -v gh >/dev/null 2>&1 || die "gh is required"
  DATA=$(gh pr list -R "$REPO" --state merged --limit "$LIMIT" \
    --json number,title,author,createdAt,mergedAt,additions,deletions,reviews)
fi

jq -r '
  def hrs($a; $b): (($b | fromdateiso8601) - ($a | fromdateiso8601)) / 3600 | . * 10 | round / 10;
  ["PR", "lines", "open->merge h", "open->1st human review h", "title"],
  (.[] as $p
    | ([$p.reviews[]?
        | select((.author.login // "") != $p.author.login
                 and ((.author.login // "") | endswith("[bot]") | not)
                 and .submittedAt != null)
        | .submittedAt] | sort | first) as $first
    | [("#" + ($p.number | tostring)),
       (($p.additions + $p.deletions) | tostring),
       (hrs($p.createdAt; $p.mergedAt) | tostring),
       (if $first then (hrs($p.createdAt; $first) | tostring) else "n/a" end),
       ($p.title | .[0:60])])
  | @tsv' <<<"$DATA" | column -t -s "$(printf '\t')"
