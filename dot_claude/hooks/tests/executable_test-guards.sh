#!/usr/bin/env bash
# Tests for pr-create-guard, test-run-guard and dangerous-guard. Run: bash test-guards.sh
set -uo pipefail
dir="$(cd "$(dirname "$0")/.." && pwd)"
pass=0 fail=0
check() { # hook want command
  local got=allow
  jq -n --arg c "$3" '{tool_input:{command:$c}}' | HOME="$HOME" bash "$dir/executable_$1.sh" | grep -q deny && got=deny
  if [ "$got" = "$2" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL $1 want $2: $3"; fi
}
check pr-create-guard deny 'gh pr create --title x'
check pr-create-guard deny 'cd a && gh-axi pr create'
check pr-create-guard allow 'SHIP_IT=1 gh pr create --title x'
check pr-create-guard allow 'gh pr view 3'
check test-run-guard deny 'pytest tests/test_a.py'
check test-run-guard deny 'uv run pytest -x'
check test-run-guard deny 'npx vitest run'
check test-run-guard deny 'cd web && playwright test'
check test-run-guard allow 'test-local pytest tests/a.py'
check test-run-guard allow 'TEST_LOCAL_OK=1 pytest a'
check test-run-guard allow 'pip install pytest'
check test-run-guard allow 'git log --oneline'
check dangerous-guard deny 'rm -rf build'
check dangerous-guard deny 'git reset --hard HEAD~1'
check dangerous-guard deny 'git push --force origin x'
check dangerous-guard deny 'git push -f'
check dangerous-guard allow 'DANGEROUS_OK=1 rm -rf build'
check dangerous-guard allow 'rm file.txt'
check dangerous-guard allow 'git push --force-with-lease'
check pr-create-guard allow 'git commit -m "mentions gh pr create in text"'
check dangerous-guard allow 'git commit -m "never rm -rf or git reset --hard"'
check dangerous-guard deny 'cd x && rm -rf y'
# Both harnesses wire the guards. Codex sends the same tool_input.command for Bash.
root="$dir/../.."
for tmpl in "$root/dot_claude/settings.json.tmpl" "$root/dot_codex/private_hooks.json.tmpl"; do
  # The installed copy under ~/.claude has no templates.
  [ -d "$root/dot_claude" ] || continue
  for g in pr-create-guard test-run-guard; do
    if grep -q "/$g.sh" "$tmpl"; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL $g not wired in ${tmpl##*/}"; fi
  done
done
# A tool that is not a shell command passes.
for g in pr-create-guard test-run-guard dangerous-guard; do
  out="$(printf '{"tool_name":"mcp__x__y","tool_input":{"title":"gh pr create"}}' | bash "$dir/executable_$g.sh")"
  if [ -z "$out" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL $g on a non-shell payload: $out"; fi
done
echo "$pass passed, $fail failed"
[ "$fail" = 0 ]
