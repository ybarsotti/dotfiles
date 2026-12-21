#!/usr/bin/env bash
# on-stop.sh — the Stop hook of this repo. It runs scripts/check.sh when the working tree has
# changes, and it blocks the stop (exit 2) when a check fails. The agent reads stderr and fixes it.
# It blocks once per stop: stop_hook_active in the payload means the agent already retried.
set -uo pipefail
payload="$(cat)"
command -v jq >/dev/null || exit 0
[ "$(jq -r '.stop_hook_active // false' <<<"$payload")" = true ] && exit 0
cd "${CLAUDE_PROJECT_DIR:-$(dirname "$0")/../..}" || exit 0
[ -n "$(git status --porcelain 2>/dev/null)" ] || exit 0
if ! bash scripts/check.sh >&2; then
  echo "Checks failed. Fix them before you stop." >&2
  exit 2
fi
exit 0
