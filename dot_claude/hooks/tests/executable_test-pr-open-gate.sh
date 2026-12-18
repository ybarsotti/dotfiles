#!/usr/bin/env bash
# Tests for pr-open-gate.sh with a stub `gh`. Run: bash test-pr-open-gate.sh
set -uo pipefail
hook="$(cd "$(dirname "$0")/.." && pwd)/executable_pr-open-gate.sh"
[ -f "$hook" ] || hook="$HOME/.claude/hooks/pr-open-gate.sh"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/bin"
cat >"$tmp/bin/gh" <<'STUB'
#!/usr/bin/env bash
case "$*" in
  *"--json state"*) echo "${STUB_STATE:-OPEN}" ;;
  *"--json author"*) echo "${STUB_AUTHOR:-me}" ;;
  "api user -q .login") echo me ;;
esac
STUB
chmod +x "$tmp/bin/gh"
export PATH="$tmp/bin:$PATH" PR_WATCH_STATE="$tmp/state"
pass=0 fail=0
t() { # name want transcript-body [payload-extra]
  rm -rf "$tmp/state"
  printf '%s\n' "$3" >"$tmp/t.jsonl"
  local got
  printf '{"transcript_path":"%s"%s}' "$tmp/t.jsonl" "${4:-}" | bash "$hook" 2>/dev/null; got=$?
  if [ "$got" = "$2" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL $1: want $2 got $got"; fi
}
OPENED='{"type":"assistant","message":{"content":"gh pr create ... https://github.com/o/r/pull/7"}}'
t "blocks an open PR with no watcher" 2 "$OPENED"
t "no gh pr create in the session" 0 '{"type":"user","message":{"content":"see https://github.com/o/r/pull/7"}}'
t "stop_hook_active" 0 "$OPENED" ',"stop_hook_active":true'
t "escape phrase" 0 "$OPENED
"'{"type":"user","message":{"content":"encerrar mesmo assim"}}'
STUB_STATE=MERGED t "merged PR" 0 "$OPENED"
STUB_AUTHOR=someone t "someone else's PR" 0 "$OPENED"
# A live watcher lets the session end. `tail -f` stands in for the watcher process.
mkdir -p "$tmp/state"; tail -f /dev/null & echo $! >"$tmp/state/o-r-7.pid"
printf '%s\n' "$OPENED" >"$tmp/t.jsonl"
printf '{"transcript_path":"%s"}' "$tmp/t.jsonl" | bash "$hook" 2>/dev/null; got=$?
[ "$got" = 0 ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL live watcher: got $got"; }
kill $! 2>/dev/null
# Only one block per PR.
rm -rf "$tmp/state"
printf '{"transcript_path":"%s"}' "$tmp/t.jsonl" | bash "$hook" 2>/dev/null
printf '{"transcript_path":"%s"}' "$tmp/t.jsonl" | bash "$hook" 2>/dev/null; got=$?
[ "$got" = 0 ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL second block: got $got"; }
echo "$pass passed, $fail failed"
[ "$fail" = 0 ]
