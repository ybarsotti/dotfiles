#!/usr/bin/env bash
# Checks that stdin-guard.sh refuses `cat > file` with no input and passes the safe forms.
set -uo pipefail
HOOK="$(cd "$(dirname "$0")/.." && pwd)/executable_stdin-guard.sh"
fail=0
check() { # expect deny|pass, command
  got=pass
  printf '%s' "$2" | jq -Rs '{tool_input:{command:.}}' | bash "$HOOK" | grep -q deny && got=deny
  if [ "$got" = "$1" ]; then echo "ok: $1 $2"; else echo "FAIL: $1 $2"; fail=1; fi
}
check deny 'cat > /tmp/x'
check deny 'cd a && cat >> f.txt'
check deny "$(printf 'echo a\ncat > f')"
check pass "$(printf "cat > f <<'EOF'\nx\nEOF")"
check pass 'echo hi | cat > f'
check pass 'cat a.txt > b'
check pass 'printf x > f'
exit "$fail"
