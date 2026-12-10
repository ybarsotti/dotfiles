#!/usr/bin/env bash
# Checks that layer-check.sh fails only on lines that the branch adds, and only in a repository with rules.
set -uo pipefail
HOOK="$(cd "$(dirname "$0")/.." && pwd)/executable_layer-check.sh"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
R="$T/repo"; mkdir -p "$R/app/services" "$R/app/tests" "$T/.config/layer-rules"
cat >"$T/.config/layer-rules/demo.json" <<'EOF'
{"skip": ["/tests/"], "rules": [
  {"path": "/services/", "pattern": "\\.objects\\b", "fix": "query in a service: use the repository"},
  {"path": "\\.py$", "pattern": "\\bAny\\b", "fix": "Any: use a real type"}]}
EOF
git -C "$R" init -q -b main && git -C "$R" remote add origin git@example.com:x/demo.git
printf 'rows = Order.objects.all()\n' >"$R/app/services/old.py"
git -C "$R" add . && git -C "$R" -c user.name=t -c user.email=t@t commit -qm base
git -C "$R" update-ref refs/remotes/origin/main HEAD
fail=0
check() { # name, file, expect pass|block, [home]
  out="$(jq -n --arg c "$R" --arg f "$2" '{cwd: $c, tool_input: {file_path: $f}}' | HOME="${4:-$T}" bash "$HOOK" 2>&1)"; code=$?
  got=pass; [ "$code" = 2 ] && got=block
  if [ "$got" = "$3" ]; then echo "ok: $1"; else echo "FAIL: $1 (exit $code) $out"; fail=1; fi
}
check "old query in a service is not judged" app/services/old.py pass
printf 'rows = Order.objects.all()\nx = Location.objects.get(pk=1)\n' >"$R/app/services/old.py"
check "added query in a service blocks" app/services/old.py block
check "no rules file for the repo" app/services/old.py pass "$T/elsewhere"
printf 'rows = Order.objects.all()\nx = Location.objects.get(pk=1)  # layer-ok: legacy path, approved\n' >"$R/app/services/old.py"
check "layer-ok on the line passes" app/services/old.py pass
printf 'def f() -> dict[str, Any]: ...\n' >"$R/app/services/new.py"
check "untracked new file with Any blocks" "$R/app/services/new.py" block
printf 'x: Any = 1\n' >"$R/app/tests/test_x.py"
check "tests are skipped" app/tests/test_x.py pass
out="$(jq -n --arg c "$R" '{cwd: $c, tool_input: {command: "*** Begin Patch\n*** Update File: app/services/new.py\n*** End Patch"}}' | HOME="$T" bash "$HOOK" 2>&1)"
[ $? = 2 ] && echo "ok: codex patch path blocks" || { echo "FAIL: codex patch path $out"; fail=1; }
git -C "$R" add app/services/new.py
out="$(echo '{}' | (cd "$R/app" && HOME="$T" bash "$HOOK") 2>&1)"
[ $? = 2 ] && echo "ok: git mode blocks a staged file" || { echo "FAIL: git mode $out"; fail=1; }
git -C "$R" rm -q --cached app/services/new.py
out="$(echo '{}' | (cd "$R" && HOME="$T" bash "$HOOK") 2>&1)"
[ $? = 0 ] && echo "ok: git mode ignores unstaged files" || { echo "FAIL: git mode unstaged $out"; fail=1; }
exit "$fail"
