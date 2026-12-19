#!/usr/bin/env bash
# Tests for pr-metrics.sh with a fixture. Run: bash test-pr-metrics.sh
set -uo pipefail
script="$(cd "$(dirname "$0")/.." && pwd)/scripts/executable_pr-metrics.sh"
[ -f "$script" ] || script="$HOME/.claude/skills/ship-it/scripts/pr-metrics.sh"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
cat >"$tmp/in.json" <<'JSON'
[
 {"number":1,"title":"no review","author":{"login":"me"},"createdAt":"2026-12-01T00:00:00Z","mergedAt":"2026-12-01T10:00:00Z","additions":10,"deletions":5,"reviews":[]},
 {"number":2,"title":"bot first","author":{"login":"me"},"createdAt":"2026-12-01T00:00:00Z","mergedAt":"2026-12-02T00:00:00Z","additions":1,"deletions":1,
  "reviews":[{"author":{"login":"ci[bot]"},"submittedAt":"2026-12-01T01:00:00Z"},{"author":{"login":"bob"},"submittedAt":"2026-12-01T03:00:00Z"}]},
 {"number":3,"title":"two reviewers","author":{"login":"me"},"createdAt":"2026-12-01T00:00:00Z","mergedAt":"2026-12-01T12:00:00Z","additions":0,"deletions":4,
  "reviews":[{"author":{"login":"me"},"submittedAt":"2026-12-01T00:30:00Z"},{"author":{"login":"zed"},"submittedAt":"2026-12-01T06:00:00Z"},{"author":{"login":"bob"},"submittedAt":"2026-12-01T05:00:00Z"}]}
]
JSON
out=$(bash "$script" --input "$tmp/in.json") || { echo "FAIL: script exited non-zero"; exit 1; }
fail=0
chk() { grep -E "$1" <<<"$out" >/dev/null || { echo "FAIL $2"; echo "$out"; fail=1; }; }
chk '^#1 +15 +10 +n/a' "no human review prints n/a"
chk '^#2 +2 +24 +3 ' "bot review skipped"
chk '^#3 +4 +12 +5 ' "earliest human review, author review ignored"
[ "$fail" = 0 ] && echo "ok" || exit 1
