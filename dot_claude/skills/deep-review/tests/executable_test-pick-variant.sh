#!/usr/bin/env bash
# Tests for pick-variant.sh. Run from the source tree: bash executable_test-pick-variant.sh
set -uo pipefail
D="$(cd "$(dirname "$0")/.." && pwd)"
pick="$D/scripts/executable_pick-variant.sh"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
pass=0 fail=0
want() { # expected label scope prior
  local got
  got="$(cd "$tmp" && bash "$pick" "$3" "${4:-}" 2>/dev/null)"
  if [ "$got" = "$1" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL $2: want $1, got $got"; fi
}
cd "$tmp" && git init -q -b main . && git config user.email t@t && git config user.name t
echo base > a.txt && git add . && git commit -qm base
git checkout -q -b small && echo more >> a.txt && git commit -qam small
want single "small diff" main...small
want single "re-check of a fix" main...small /some/run
want single "one file" file:a.txt
git checkout -q main && git checkout -q -b big
seq 1 400 > big.txt && git add . && git commit -qm big
want default "400 lines" main...big
git checkout -q main && git checkout -q -b risky
mkdir -p app/billing && echo x > app/billing/p.py && git add . && git commit -qm risky
want default "billing path" main...risky
git checkout -q main && git checkout -q -b wide
for i in $(seq 1 10); do echo "$i" > "f$i.txt"; done && git add . && git commit -qm wide
want default "10 files" main...wide
echo "$pass passed, $fail failed"
[ "$fail" = 0 ]
