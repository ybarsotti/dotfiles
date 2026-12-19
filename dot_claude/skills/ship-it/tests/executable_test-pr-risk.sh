#!/usr/bin/env bash
# Tests for pr-risk.sh. Run: bash test-pr-risk.sh
set -uo pipefail
s="$(cd "$(dirname "$0")/.." && pwd)/scripts/executable_pr-risk.sh"
[ -f "$s" ] || s="$HOME/.claude/skills/ship-it/scripts/pr-risk.sh"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
fail=0
run() { printf '%s\n' "$@" >"$tmp/p"; bash "$s" --paths "$tmp/p"; }
# shellcheck disable=SC2254  # $3 is a glob on purpose
chk() { case "$2" in $3) ;; *) echo "FAIL $1: [$2]"; fail=1 ;; esac; }
chk "plain code"        "$(run src/app.py README.md)"                    "RISK review:*"
chk "workflow"          "$(run .github/workflows/ci.yml)"                "RISK high:*CI*"
chk "hook"              "$(run dot_claude/hooks/executable_x.sh)"        "RISK high:*hooks*"
chk "codex hooks json"  "$(run dot_codex/private_hooks.json.tmpl)"       "RISK high:*"
chk "settings"          "$(run dot_claude/settings.json.tmpl)"           "RISK high:*settings*"
chk "install script"    "$(run .chezmoiscripts/run_onchange_after_19_x.sh.tmpl)" "RISK high:*install*"
chk "migration"         "$(run app/migrations/0004_x.py)"                "RISK high:*migration*"
chk "auth"              "$(run app/auth/login.py)"                       "RISK high:*auth*"
chk "billing"           "$(run app/billing/invoice.py)"                  "RISK high:*money*"
chk "lockfile"          "$(run uv.lock)"                                 "RISK high:*lockfile*"
chk "renamed: old path counts" "$(run docs/a.md .github/workflows/old.yml)" "RISK high:*workflows/old.yml*"
chk "empty list"        "$(printf '' >"$tmp/p"; bash "$s" --paths "$tmp/p")" "RISK unclassified:*"
case "$(run src/app.py)" in *low*) echo "FAIL says low"; fail=1 ;; esac
[ "$fail" = 0 ] && echo ok || exit 1
