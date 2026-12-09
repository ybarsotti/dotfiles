#!/usr/bin/env bash
# orca-codex-trust-sync.sh — a Codex SessionStart hook.
#
# Orca runs its Codex chats from its own home (ORCA_CODEX_HOME below), with its own config.toml.
# That file keeps its own plugin hook approvals. When a plugin changes, the user approves its hooks
# once in a Codex terminal, but the Orca home keeps the old hashes. Each Orca chat prompt then
# printed "hook failed: plugin contents changed; hook approval required".
#
# This hook copies each plugin hook approval ([hooks.state."<plugin>@<marketplace>:..."]) from
# ~/.codex/config.toml into the Orca config.toml. It copies only approvals that the user already
# gave in the main home, and it never touches the approvals of hooks.json files.
set -uo pipefail
cat >/dev/null
main="${CODEX_HOME:-$HOME/.codex}/config.toml"
orca="${ORCA_CODEX_HOME:-$HOME/Library/Application Support/orca/codex-runtime-home/home}/config.toml"
[ -f "$main" ] && [ -f "$orca" ] && [ "$main" != "$orca" ] || exit 0
exec python3 - "$main" "$orca" <<'PY'
import os, re, sys, tempfile
BLOCK = re.compile(r'^\[hooks\.state\."([^"]+)"\]\n((?:(?!\[).*\n?)*)', re.M)
plugin = lambda k: "@" in k.split(":", 1)[0]
main = {m[1]: m[2] for m in BLOCK.finditer(open(sys.argv[1]).read()) if plugin(m[1])}
path = sys.argv[2]
text = open(path).read()
seen = set()
def rep(m):
    seen.add(m[1])
    return f'[hooks.state."{m[1]}"]\n{main[m[1]]}' if m[1] in main else m[0]
new = BLOCK.sub(rep, text)
for k in main.keys() - seen:
    new = new.rstrip("\n") + f'\n\n[hooks.state."{k}"]\n{main[k]}'
if new != text:
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(path))
    with os.fdopen(fd, "w") as f:
        f.write(new if new.endswith("\n") else new + "\n")
    os.chmod(tmp, os.stat(path).st_mode)
    os.replace(tmp, path)
PY
