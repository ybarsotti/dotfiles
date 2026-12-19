#!/usr/bin/env bash
# Tests for retro.sh. Run: bash test-retro.sh
set -uo pipefail
s="$(cd "$(dirname "$0")/.." && pwd)/scripts/executable_retro.sh"
[ -f "$s" ] || s="$HOME/.claude/skills/pr-approved/scripts/retro.sh"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
export RETRO_DIR="$tmp"
fail=0
want() { [ "$2" = "$3" ] || { echo "FAIL $1: want [$2] got [$3]"; fail=1; }; }
want "first add prints nothing" "" "$(bash "$s" add o/r 1 raw-dict "used a raw dict")"
want "same PR again prints nothing" "" "$(bash "$s" add o/r 1 raw-dict "again")"
want "other slug prints nothing" "" "$(bash "$s" add o/r 2 other "x")"
got=$(bash "$s" add o/r 3 raw-dict "used a raw dict again")
case "$got" in "REPEAT #1 "*) ;; *) echo "FAIL repeat: [$got]"; fail=1 ;; esac
want "other repo is separate" "" "$(bash "$s" add o/other 9 raw-dict "x")"
want "rows kept once per PR" "3" "$(wc -l <"$tmp/o-r.tsv" | tr -d ' ')"
bash "$s" add o/r x bad "t" 2>/dev/null; want "bad pr exits 2" "2" "$?"
[ "$fail" = 0 ] && echo ok || exit 1
