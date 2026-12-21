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
want single "one small file" file:a.txt
git checkout -q main && git checkout -q -b big
seq 1 400 > big.txt && git add . && git commit -qm big
want default "400 lines" main...big
git checkout -q main && git checkout -q -b risky
mkdir -p app/billing && echo x > app/billing/p.py && git add . && git commit -qm risky
want default "billing path" main...risky
git checkout -q main && git checkout -q -b wide
for i in $(seq 1 10); do echo "$i" > "f$i.txt"; done && git add . && git commit -qm wide
want default "10 files" main...wide
git checkout -q main && git checkout -q -b names
mkdir -p src && echo x > src/auth-service.ts && echo x > 2026_add_permissions.sql && git add . && git commit -qm names
want default "auth-service name" main...names
git checkout -q main && git checkout -q -b plain
mkdir -p src && echo x > src/author.ts && echo x > src/controller.py && git add . && git commit -qm plain
want single "author and controller are not risky" main...plain
git checkout -q names
want default "risky single file" file:src/auth-service.ts
git checkout -q big
want default "big single file" file:big.txt
if (cd "$tmp" && bash "$pick" nope...nope2 >/dev/null 2>&1); then fail=$((fail + 1)); echo "FAIL bad scope must exit non-zero"; else pass=$((pass + 1)); fi
echo "$pass passed, $fail failed"
[ "$fail" = 0 ]
