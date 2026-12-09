#!/usr/bin/env bash
# Checks that orca-codex-trust-sync.sh copies plugin hook approvals and leaves the rest alone.
set -uo pipefail
HOOK="$(cd "$(dirname "$0")/.." && pwd)/executable_orca-codex-trust-sync.sh"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
mkdir -p "$T/main" "$T/orca"
cat >"$T/main/config.toml" <<'EOF'
model = "x"

[hooks.state."omo@lab:hooks/a.json:user_prompt_submit:0:0"]
trusted_hash = "sha256:new"
trusted_content_hash = "sha256:content"

[hooks.state."omo@lab:hooks/b.json:stop:0:0"]
trusted_hash = "sha256:b"

[hooks.state."/main/hooks.json:stop:0:0"]
trusted_hash = "sha256:main-file"
EOF
cat >"$T/orca/config.toml" <<'EOF'
model = "y"

[hooks.state."omo@lab:hooks/a.json:user_prompt_submit:0:0"]
trusted_hash = "sha256:old"

[hooks.state."/orca/hooks.json:stop:0:0"]
trusted_hash = "sha256:orca-file"

[mcp_servers.x]
command = "x"
EOF
echo '{}' | CODEX_HOME="$T/main" ORCA_CODEX_HOME="$T/orca" bash "$HOOK"
out="$(cat "$T/orca/config.toml")"
fail=0
check() { if grep -qF "$2" <<<"$out"; then echo "ok: $1"; else echo "FAIL: $1"; fail=1; fi; }
check "stale plugin approval replaced" 'trusted_content_hash = "sha256:content"'
check "missing plugin approval added" 'omo@lab:hooks/b.json:stop:0:0'
check "Orca hooks.json approval kept" 'sha256:orca-file'
check "other tables kept" '[mcp_servers.x]'
check "Orca settings kept" 'model = "y"'
grep -qF 'sha256:old' <<<"$out" && { echo "FAIL: old hash left"; fail=1; } || echo "ok: old hash gone"
grep -qF 'main-file' <<<"$out" && { echo "FAIL: main hooks.json approval copied"; fail=1; } || echo "ok: main hooks.json approval not copied"
python3 -c "import tomllib,sys; tomllib.load(open(sys.argv[1],'rb'))" "$T/orca/config.toml" && echo "ok: valid TOML" || fail=1
exit "$fail"
