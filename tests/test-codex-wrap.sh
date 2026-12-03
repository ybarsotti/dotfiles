#!/usr/bin/env bash
# Checks that the codex wrapper bypasses hook trust only in the user's own repositories.
# Run from the chezmoi source: bash tests/test-codex-wrap.sh
set -euo pipefail
export CODEX_WRAP_NO_UPDATE=1  # never start a real update from the test

WRAP="$(cd "$(dirname "$0")/.." && pwd)/dot_local/libexec/codex-wrap/executable_codex"
tmp="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin"
# shellcheck disable=SC2016
printf '#!/bin/sh\necho "$*"\n' >"$tmp/bin/codex"
chmod +x "$tmp/bin/codex"

fail=0
check() { # name, directory, origin ("" for no repository), expected: yes or no
  mkdir -p "$2"
  if [ -n "$3" ]; then git -C "$2" init -q && git -C "$2" remote add origin "$3"; fi
  out="$(cd "$2" && HOME="$tmp" GIT_CONFIG_GLOBAL=/dev/null PATH="$tmp/bin:/usr/bin:/bin" sh "$WRAP" run)"
  got=no
  case "$out" in *--dangerously-bypass-hook-trust*) got=yes ;; esac
  if [ "$got" = "$4" ]; then echo "ok: $1"; else echo "FAIL: $1"; fail=1; fi
}

check "own repository over SSH" "$tmp/Developer/a" git@github.com:ybarsotti/a.git yes
check "own repository over HTTPS" "$tmp/Developer/b" https://github.com/ybarsotti/b.git yes
check "third-party clone" "$tmp/Developer/c" git@github.com:someone/c.git no
check "look-alike owner" "$tmp/Developer/d" https://github.com/ybarsotti-evil/d.git no
check "directory with no repository" "$tmp/Developer/e" "" no
mkdir -p "$tmp/Developer/g" && git -C "$tmp/Developer/g" init -q
check "local repository with no remote" "$tmp/Developer/g" "" yes
mkdir -p "$tmp/orca/workspaces/h"
check "own repository in an Orca workspace" "$tmp/orca/workspaces/h" git@github.com:ybarsotti/h.git yes
check "own origin outside the trusted folders" "$tmp/Downloads/f" git@github.com:ybarsotti/f.git no
mkdir -p "$tmp/.config/codex-wrap" && printf 'workorg\n' >"$tmp/.config/codex-wrap/trusted-owners"
check "owner listed in trusted-owners" "$tmp/Developer/i" git@github.com:workorg/i.git yes
check "look-alike of a listed owner" "$tmp/Developer/j" git@github.com:workorg-evil/j.git no
exit "$fail"
