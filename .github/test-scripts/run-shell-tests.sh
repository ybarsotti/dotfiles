#!/usr/bin/env bash
# Run every tracked shell test. A test is a test*.sh file under a tests/ folder.
set -uo pipefail
cd "$(dirname "$0")/../.." || exit 1
failed=()
while IFS= read -r t; do
  # ponytail: test-stop-hooks.sh needs macOS and points at a removed script. Repair or delete it.
  [ "$t" = tests/test-stop-hooks.sh ] && continue
  echo "== $t"
  bash "$t" </dev/null || failed+=("$t")
done < <(git ls-files | grep -E '(^|/)tests/(executable_)?test[-_][^/]*\.sh$')
[ "${#failed[@]}" = 0 ] || { printf 'FAILED: %s\n' "${failed[@]}" >&2; exit 1; }
echo "all shell tests passed"
