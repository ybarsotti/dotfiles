#!/usr/bin/env bash
# collect-context.sh — assembles context.md for reviewers.
#
# Usage: collect-context.sh <run-dir> <scope> [task-id]
#
# Scope values:
#   main...HEAD            git range (default for branch review)
#   PR-1234                GitHub PR number (uses gh)
#   file:path/to/file.ext  single-file diff vs base
#   <any git ref>          arbitrary git diff target

set -euo pipefail

RUN_DIR="$1"
SCOPE="${2:-main...HEAD}"
TASK_ID="${3:-}"
OUT="${RUN_DIR}/context.md"

err() { printf 'collect-context: ERROR: %s\n' "$*" >&2; exit 1; }
log() { printf 'collect-context: %s\n' "$*" >&2; }

REPO_ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || err "not in a git repo"
REPO_NAME=$(basename "$REPO_ROOT")
REPO_REMOTE=$(git -C "$REPO_ROOT" remote get-url origin 2>/dev/null || echo none)
BRANCH=$(git rev-parse --abbrev-ref HEAD)
COMMIT=$(git rev-parse --short HEAD)

# --- Resolve scope into a diff command + base description ---
DIFF_CMD=""
SCOPE_DESC=""
case "$SCOPE" in
  PR-*)
    PR_NUM="${SCOPE#PR-}"
    command -v gh >/dev/null 2>&1 || err "gh CLI required for PR scope"
    DIFF_CMD="gh pr diff $PR_NUM"
    SCOPE_DESC="GitHub PR #${PR_NUM}"
    ;;
  file:*)
    FILE_PATH="${SCOPE#file:}"
    [ -f "$FILE_PATH" ] || err "file not found: $FILE_PATH"
    DIFF_CMD="git diff main...HEAD -- $FILE_PATH"
    SCOPE_DESC="single file: $FILE_PATH (vs main)"
    ;;
  *)
    DIFF_CMD="git diff $SCOPE"
    SCOPE_DESC="git range: $SCOPE"
    ;;
esac

# --- Run the diff ---
DIFF_OUTPUT=$(eval "$DIFF_CMD" 2>/dev/null) || err "diff command failed: $DIFF_CMD"

# Workflow folders (`.workflow/`, `.<name>workflow/`) hold run records and evidence, not
# product code. One run added 5,000 lines of them, and the reviewers failed on the context
# size. Drop their file blocks from the diff and their paths from the file list.
WORKFLOW_PATHS='(^|/)\.[^/]*workflow/'
DIFF_OUTPUT=$(printf '%s\n' "$DIFF_OUTPUT" | awk -v re="$WORKFLOW_PATHS" '
  /^diff --git / { path = $3; sub(/^a\//, "", path); skip = (path ~ re) }
  !skip')

if [ -z "$DIFF_OUTPUT" ]; then
  err "diff is empty — nothing to review for scope '$SCOPE'"
fi

# Bind the run to the code it reviewed. A report read after another commit lands is a
# report about a diff that no longer exists, and nothing else in the run says so.
# check-stale.sh recomputes this hash and compares.
sha256() { if command -v sha256sum >/dev/null 2>&1; then sha256sum; else shasum -a 256; fi | cut -d' ' -f1; }
printf '%s' "$DIFF_OUTPUT" | sha256 > "${RUN_DIR}/diff.sha256"
printf '%s' "$SCOPE" > "${RUN_DIR}/scope"

# --- File-list + stats ---
case "$SCOPE" in
  PR-*)
    FILES=$(gh pr view "${SCOPE#PR-}" --json files -q '.files[].path' 2>/dev/null || echo "")
    STATS=$(echo "$DIFF_OUTPUT" | awk '/^\+[^+]/{add++} /^-[^-]/{del++} END{printf "%d insertions, %d deletions", add+0, del+0}')
    FILE_COUNT=$(echo "$FILES" | grep -c . || true)
    ;;
  file:*)
    FILES="${SCOPE#file:}"
    FILE_COUNT=1
    STATS=$(echo "$DIFF_OUTPUT" | awk '/^\+[^+]/{add++} /^-[^-]/{del++} END{printf "%d insertions, %d deletions", add+0, del+0}')
    ;;
  *)
    FILES=$(git diff --name-only "$SCOPE" 2>/dev/null || echo "")
    FILE_COUNT=$(echo "$FILES" | grep -c . || true)
    STATS=$(git diff --shortstat "$SCOPE" 2>/dev/null || echo "(stats unavailable)")
    ;;
esac
FILES=$(printf '%s\n' "$FILES" | grep -vE "$WORKFLOW_PATHS" || true)
FILE_COUNT=$(echo "$FILES" | grep -c . || true)

# --- Categorize files (lightweight stack detection) ---
# Order matters: more specific patterns must precede generic ones (e.g. *.proto
# before *.ts so that proto-generated *_pb.ts is caught as PROTO not FRONTEND, and UI files
# before server paths so that a component under api/ stays FRONTEND).
declare -a BACKEND FRONTEND PROTO MIGRATION INFRA DOCS CONFIG OTHER
while IFS= read -r f; do
  [ -z "$f" ] && continue
  case "$f" in
    *.proto|*/gen/*|*_pb.ts|*_pb.go|*_connect.ts)         PROTO+=("$f") ;;
    *.sql|*/migrations/*|*/seeds/*)                       MIGRATION+=("$f") ;;
    Dockerfile*|docker-compose*|.github/*|*/k8s/*|Justfile|justfile) INFRA+=("$f") ;;
    *.md|docs/*)                                          DOCS+=("$f") ;;
    *.tsx|*.jsx|*-client/*|*/components/*|*.css|*.scss)   FRONTEND+=("$f") ;;
    # Server code inside a web app (apps/web/src/server/...) is backend, whatever its language.
    *.go|*.py|*.rb|*.java|*.kt|*.rs|*.php|*.cs|*.ex|*.exs|*/internal/*|*/cmd/*|*-backend/*|\
    */server/*|*/api/*|*/services/*|*/routers/*|*/repositories/*|*/models/*|*/db/*) BACKEND+=("$f") ;;
    *.ts|*.js)                                            FRONTEND+=("$f") ;;
    .env*|*.toml|*.yaml|*.yml|*.json)                     CONFIG+=("$f") ;;
    *)                                                    OTHER+=("$f") ;;
  esac
done <<< "$FILES"

format_list() {
  local arr=("$@")
  if [ "${#arr[@]}" -eq 0 ]; then echo "(none)"
  else printf '%s\n' "${arr[@]}" | sed 's/^/  - /'; fi
}

# --- Linked task body (best-effort) ---
TASK_SECTION=""
if [ -z "$TASK_ID" ]; then
  # Auto-detect from branch name then commit messages
  TASK_ID=$(echo "$BRANCH" | grep -oE '[A-Z]+-[0-9]+' | head -1 || true)
  [ -z "$TASK_ID" ] && TASK_ID=$(git log -10 --pretty=%B 2>/dev/null | grep -oE '[A-Z]+-[0-9]+' | head -1 || true)
fi

if [ -n "$TASK_ID" ]; then
  TASK_BODY=""
  # Try lineark CLI (Linear)
  if command -v lineark >/dev/null 2>&1; then
    TASK_BODY=$(lineark issue view "$TASK_ID" 2>/dev/null || true)
  fi
  if [ -z "$TASK_BODY" ]; then
    TASK_BODY="(task ID detected: ${TASK_ID}, but no integration available to fetch body — reviewers should note this gap)"
  fi
  TASK_SECTION="## Linked task

ID: ${TASK_ID}

\`\`\`
${TASK_BODY}
\`\`\`
"
fi

# --- Write context.md ---
cat > "$OUT" <<EOF
# Review Context

## Repo
- name: ${REPO_NAME}
- remote: ${REPO_REMOTE}
- branch: ${BRANCH}
- commit: ${COMMIT}
- scope: ${SCOPE_DESC}

## Diff stats
- files changed: ${FILE_COUNT}
- ${STATS}

## Changed files by category
### Backend
$(format_list "${BACKEND[@]}")

### Frontend
$(format_list "${FRONTEND[@]}")

### Proto / generated
$(format_list "${PROTO[@]}")

### Migrations / SQL
$(format_list "${MIGRATION[@]}")

### Infra / CI
$(format_list "${INFRA[@]}")

### Docs
$(format_list "${DOCS[@]}")

### Config
$(format_list "${CONFIG[@]}")

### Other
$(format_list "${OTHER[@]}")

${TASK_SECTION}

## Diff

\`\`\`diff
${DIFF_OUTPUT}
\`\`\`
EOF

# Mutation survivors and overlapping tests, when the repository has the recipes.
"$(dirname "${BASH_SOURCE[0]}")/test-signals.sh" "$REPO_ROOT" "$SCOPE" "$FILES" >> "$OUT" \
  || log "test signals unavailable"

# Local security scanners on the changed files and the diff, for the security reviewer.
printf '%s\n' "$DIFF_OUTPUT" | "$(dirname "${BASH_SOURCE[0]}")/security-signals.sh" "$REPO_ROOT" "$SCOPE" "$FILES" >> "$OUT" \
  || log "security signals unavailable"

# Existing functions with the same body as a function the diff adds, for simplicity and architecture.
python3 -I "$(dirname "${BASH_SOURCE[0]}")/dup-signals.py" "$REPO_ROOT" "$SCOPE" >> "$OUT" 2>/dev/null \
  || log "duplicate signals unavailable"

# A domain file that the diff adds to the core of a package that has extension folders, for
# architecture.
python3 -I "$(dirname "${BASH_SOURCE[0]}")/core-signals.py" "$REPO_ROOT" "$SCOPE" >> "$OUT" 2>/dev/null \
  || log "core signals unavailable"

# Literal None for a value the caller has, and long positional argument lists, for correctness
# and simplicity.
python3 -I "$(dirname "${BASH_SOURCE[0]}")/call-signals.py" "$REPO_ROOT" "$SCOPE" >> "$OUT" 2>/dev/null \
  || log "call signals unavailable"

# A fix round: the diff above holds only the fix. Reviewers check the earlier findings
# against it and review only the lines it changed.
if [ -n "${PRIOR_RUN:-}" ] && [ -f "${PRIOR_RUN}/findings.jsonl" ]; then
  {
    printf '\n## Fix round\n\n'
    printf 'This review covers only the fix of the findings below. The diff above is the fix.\n'
    printf 'For each finding, say whether the diff fixes it. Review only the lines that the diff\n'
    printf 'changed, and report a new finding only when those lines cause it. Do not report on\n'
    printf 'code outside the diff: the earlier round already reviewed it.\n\n'
    jq -r 'select(.severity != "LOW" and .severity != "QUESTION")
      | "- [\(.severity)] \(.persona): \(.title) (\(.file):\(.line))"' "${PRIOR_RUN}/findings.jsonl"
  } >> "$OUT"
fi

log "wrote $OUT (${FILE_COUNT} files, $(wc -l < "$OUT") lines)"
