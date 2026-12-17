#!/usr/bin/env bash
# layer-check.sh — a PostToolUse hook (Edit|Write) for Claude Code and Codex, and a git
# pre-commit check (~/.config/git/hooks/pre-commit) for every other agent, such as Capy.
#
# Agents kept putting code in the wrong layer: a query or a permission check in a service, and
# `Any` in a type. A review caught it, and the next run did it again. This hook checks the lines
# that the branch adds, right after each edit. On a violation it exits 2, so the agent reads
# the error, with the place where the code belongs, and fixes it before it goes on.
#
# The rules live outside this public repository, one file per repository:
#   ~/.config/layer-rules/<origin repo name>.json
#   {"skip": ["/tests/"], "rules": [{"path": "<regex>", "pattern": "<regex>", "fix": "<where it goes>"}]}
# A repository without a rules file costs nothing. Only lines that the branch adds (against
# the merge-base with origin) count, so old code does not fail. Exception: put `layer-ok: <reason>`
# on the line.
set -uo pipefail
payload="$(cat)"
command -v python3 >/dev/null || exit 0
exec python3 - "$payload" <<'PY'
import json, os, re, subprocess, sys

p = json.loads(sys.argv[1] or "{}")
cwd = p.get("cwd") or os.getcwd()
git = lambda *a: subprocess.run(["git", "-C", cwd, *a], capture_output=True, text=True)
root = git("rev-parse", "--show-toplevel").stdout.strip()
url = git("remote", "get-url", "origin").stdout.strip()
if not root or not url:
    sys.exit(0)
name = re.sub(r"\.git$", "", url.rstrip("/").rsplit("/", 1)[-1].rsplit(":", 1)[-1])
rules_file = os.path.expanduser(f"~/.config/layer-rules/{name}.json")
if not os.path.isfile(rules_file):
    sys.exit(0)
cfg = json.load(open(rules_file))
rules, skip = cfg.get("rules", []), cfg.get("skip", [])

# The edited files: Claude Code gives file_path; a Codex patch names them in its text.
# Without tool_input (the git pre-commit hook sends {}), the staged files.
ti = p.get("tool_input") or {}
if not ti:
    files = git("diff", "--cached", "--name-only", "--diff-filter=AM").stdout.split()
    cwd = root
else:
    files = [ti["file_path"]] if isinstance(ti, dict) and ti.get("file_path") else \
        re.findall(r"\*\*\* (?:Update|Add) File: (\S+)", json.dumps(ti).replace("\\n", "\n"))
files = [os.path.relpath(os.path.join(cwd, f), root) for f in files]
skipped = lambda f: any(s in f for s in skip)
# A rule with "tests": true also checks the skipped paths (tests, migrations).
applies = lambda r, f: re.search(r["path"], f) and (r.get("tests") or not skipped(f))
files = [f for f in files if any(applies(r, f) for r in rules)]
if not files:
    sys.exit(0)

base = ""
for ref in ("origin/HEAD", "origin/main", "origin/master"):
    base = git("merge-base", "HEAD", ref).stdout.strip()
    if base:
        break
base = base or "HEAD"

errors = []
for f in files:
    if not os.path.isfile(os.path.join(root, f)):
        continue
    if git("ls-files", "--error-unmatch", "--", os.path.join(root, f)).returncode:
        added = list(enumerate(open(os.path.join(root, f), errors="replace").read().splitlines(), 1))
    else:
        added, n = [], 0
        for raw in git("diff", "-U0", base, "--", os.path.join(root, f)).stdout.splitlines():
            if m := re.match(r"@@ .*\+(\d+)", raw):
                n = int(m[1])
            elif raw.startswith("+") and not raw.startswith("+++"):
                added.append((n, raw[1:]))
                n += 1
    for n, text in added:
        if "layer-ok:" in text:
            continue
        for r in rules:
            if applies(r, f) and re.search(r["pattern"], text):
                errors.append(f"{f}:{n}: {r['fix']}\n    {text.strip()}")

if errors:
    print(f"Layer check failed ({rules_file}). Fix each line before you go on:", file=sys.stderr)
    print("\n".join(errors), file=sys.stderr)
    print("A real exception needs `layer-ok: <reason>` on the line, and the user's approval.", file=sys.stderr)
    sys.exit(2)
PY
