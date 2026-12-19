#!/usr/bin/env bash
# retro.sh — keeps the optional retro line of a merged PR and spots a repeat.
#
# Usage: retro.sh add <owner/name> <pr> <slug> <what the user corrected, one line>
#
# One file per repo: $RETRO_DIR/<owner>-<name>.tsv (default ~/.claude/retros), one row per
# retro: date, PR, slug, text. `add` prints `REPEAT #<pr> <date>` for each earlier row with the
# same slug on a different PR of the same repo, else prints nothing. A repeat is a suggestion
# to run `correct`; it never runs `correct`. Adding the same PR and slug twice writes nothing.
set -euo pipefail

die() { printf 'retro.sh: %s\n' "$*" >&2; exit 2; }
[ "${1:-}" = add ] && [ $# -eq 5 ] || die "usage: retro.sh add <owner/name> <pr> <slug> <text>"
REPO=$2 PR=${3#\#} SLUG=$4 TEXT=$5
case "$PR" in ''|*[!0-9]*) die "pr must be a number" ;; esac
case "$SLUG" in ''|*[!a-z0-9-]*) die "slug must be kebab-case (a-z, 0-9, -)" ;; esac

DIR="${RETRO_DIR:-$HOME/.claude/retros}"
FILE="$DIR/${REPO//\//-}.tsv"
mkdir -p "$DIR"
touch "$FILE"

awk -F'\t' -v s="$SLUG" -v p="$PR" '$3 == s && $2 != p { print "REPEAT #" $2 " " $1 }' "$FILE"
awk -F'\t' -v s="$SLUG" -v p="$PR" '$3 == s && $2 == p { f = 1 } END { exit !f }' "$FILE" && exit 0
printf '%s\t%s\t%s\t%s\n' "$(date +%F)" "$PR" "$SLUG" "${TEXT//$'\t'/ }" >>"$FILE"
