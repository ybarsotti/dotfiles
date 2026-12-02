#!/usr/bin/env bash
# check-mermaid.sh FILE.md — parse each ```mermaid block of a Markdown file with the Mermaid CLI.
# Exit 0 when the file has no Mermaid block or every block parses. Exit 1 with the parse error
# otherwise. Exit 0 with a warning when the CLI cannot run, so a broken tool never blocks work.
#
# GitHub renders with the same parser, so a block that fails here shows "Unable to render" on the PR.
set -uo pipefail

file="${1:?usage: check-mermaid.sh FILE.md}"
[ -f "$file" ] || { echo "check-mermaid: no file $file" >&2; exit 1; }
grep -q '^[[:space:]]*```mermaid' "$file" || exit 0

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
chrome="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
if [ -x "$chrome" ]; then
  printf '{"executablePath":"%s","headless":"new"}\n' "$chrome" > "$tmp/pp.json"
else
  echo '{"headless":"new"}' > "$tmp/pp.json"
fi

cp "$file" "$tmp/in.md"
if timeout 120 npx -y -p @mermaid-js/mermaid-cli@11.4.2 mmdc -q -p "$tmp/pp.json" \
  -i "$tmp/in.md" -o "$tmp/out.md" >/dev/null 2>"$tmp/err"; then
  exit 0
fi

if grep -qE 'Parse error|Lexical error|Syntax error|UnknownDiagramError' "$tmp/err"; then
  echo "check-mermaid: a Mermaid block in $file does not parse. GitHub shows it as broken." >&2
  grep -m1 -A3 -E 'Parse error|Lexical error|Syntax error|UnknownDiagramError' "$tmp/err" >&2
  echo "Common fixes: quote labels that hold ( ) [ ] { } : ; # or quotes, as A[\"Order (total)\"]; do not name a node 'end'; one statement per line." >&2
  exit 1
fi
echo "check-mermaid: the Mermaid CLI could not run; the diagram was not checked:" >&2
head -3 "$tmp/err" >&2
exit 0
