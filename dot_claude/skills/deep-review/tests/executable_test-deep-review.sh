#!/usr/bin/env bash
# Tests for the Task 12 slimming of deep-review/SKILL.md: it should call
# dispatch.sh/reviewer.sh instead of restating their internals in prose, and
# stay under the pre-slimming line-count baseline without losing any rule
# an agent actually needs to follow correctly.
set -eufo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)
# shellcheck source=/dev/null
. "${ROOT}/dot_claude/skills/_shared/executable_assert.sh"

SKILL_MD="${ROOT}/dot_claude/skills/deep-review/SKILL.md"

# Scripts resolve both the source-tree name (executable_foo.sh) and the
# deployed name (foo.sh) — same convention as the deep-plan
# suite, so this test keeps working after `chezmoi apply` strips the prefix.
DISPATCH="${ROOT}/dot_claude/skills/deep-review/scripts/executable_dispatch.sh"
[ -f "$DISPATCH" ] || DISPATCH="${ROOT}/dot_claude/skills/deep-review/scripts/dispatch.sh"
COLLECT_CONTEXT="${ROOT}/dot_claude/skills/deep-review/scripts/executable_collect-context.sh"
[ -f "$COLLECT_CONTEXT" ] || COLLECT_CONTEXT="${ROOT}/dot_claude/skills/deep-review/scripts/collect-context.sh"
REVIEWER="${ROOT}/dot_claude/skills/deep-review/scripts/executable_reviewer.sh"
[ -f "$REVIEWER" ] || REVIEWER="${ROOT}/dot_claude/skills/deep-review/scripts/reviewer.sh"
AGGREGATE="${ROOT}/dot_claude/skills/deep-review/scripts/executable_aggregate.sh"
[ -f "$AGGREGATE" ] || AGGREGATE="${ROOT}/dot_claude/skills/deep-review/scripts/aggregate.sh"
RECORD="${ROOT}/dot_claude/skills/deep-review/scripts/executable_record.sh"
[ -f "$RECORD" ] || RECORD="${ROOT}/dot_claude/skills/deep-review/scripts/record.sh"
REPORT="${ROOT}/dot_claude/skills/deep-review/scripts/executable_report.sh"
[ -f "$REPORT" ] || REPORT="${ROOT}/dot_claude/skills/deep-review/scripts/report.sh"
SARIF="${ROOT}/dot_claude/skills/deep-review/scripts/executable_sarif.sh"
VERIFY_EVIDENCE="${ROOT}/dot_claude/skills/deep-review/scripts/executable_verify-evidence.sh"
CHECK_STALE="${ROOT}/dot_claude/skills/deep-review/scripts/executable_check-stale.sh"
TEST_SIGNALS="${ROOT}/dot_claude/skills/deep-review/scripts/executable_test-signals.sh"
[ -f "$TEST_SIGNALS" ] || TEST_SIGNALS="${ROOT}/dot_claude/skills/deep-review/scripts/test-signals.sh"
SEC_SIGNALS="${ROOT}/dot_claude/skills/deep-review/scripts/executable_security-signals.sh"
[ -f "$SEC_SIGNALS" ] || SEC_SIGNALS="${ROOT}/dot_claude/skills/deep-review/scripts/security-signals.sh"
[ -f "$SARIF" ] || SARIF="${ROOT}/dot_claude/skills/deep-review/scripts/sarif.sh"

# ─── Task 12: SKILL.md points at dispatch.sh's own invocation and reuse of ─
# reviewer.sh by /deep-execute, and is under the pre-slimming baseline. ────

SKILL_MD_TEXT="$(cat "$SKILL_MD")"

# Baseline history: 139 -> 165 when reviewers moved to recording findings by command
# (evidence mandatory, closed category set, severity replacing the per-reviewer verdict), then
# 165 -> 200 for Phase 4.5, which makes fixing and re-reviewing the default instead of a
# question the agent asks. Both are contracts the agent cannot derive from the scripts.
# Raise this again only for a rule of that weight, never to fit restated script internals.
assert_eq "$([ "$(wc -l <"$SKILL_MD" | tr -d ' ')" -lt 200 ] && echo yes || echo no)" yes \
  "SKILL.md: line count is under the baseline of 200"
assert_contains "$SKILL_MD_TEXT" "scripts/dispatch.sh" \
  "SKILL.md: Phase 2 still names dispatch.sh as the invocation target"
assert_contains "$SKILL_MD_TEXT" 'Skill(skill="simplify")' \
  "SKILL.md: Phase 5 still invokes the simplify skill"
assert_contains "$SKILL_MD_TEXT" "single-persona per-round reviewer for \`/deep-execute\`" \
  "SKILL.md: reviewer.sh's reuse by /deep-execute is documented"

# ─── Fix: must-survive rules pinned so the line-count metric can't be ──────
# satisfied by deleting load-bearing prose instead of restating it tighter.
# The four checks above only prove SKILL.md got shorter and still mentions
# dispatch.sh/simplify/deep-execute — every other rule in the file could be
# deleted and they'd stay green. Each assertion below pins one rule a prior
# reviewer identified as load-bearing for this skill: don't silently repair
# bad args, run the dispatcher in the foreground (so progress is visible),
# never fabricate findings, headless-only reviewers (no Orca terminals), and
# exactly one aggregator call. Matches the pattern set by
# deep-plan/tests/executable_test-deep-plan.sh ("Task 6") —
# extend THIS block, not the line-count check, if this file is slimmed again.

assert_contains "$SKILL_MD_TEXT" "Do not try to repair invalid args silently" \
  "SKILL.md: must-survive — do not silently repair invalid args"
assert_contains "$SKILL_MD_TEXT" "Don't background it" \
  "SKILL.md: must-survive — run the dispatcher in the foreground, not backgrounded"
assert_contains "$SKILL_MD_TEXT" "Never invent findings" \
  "SKILL.md: must-survive — never invent findings when a reviewer fails"
assert_contains "$SKILL_MD_TEXT" "Headless only" \
  "SKILL.md: must-survive — headless only"
assert_contains "$SKILL_MD_TEXT" "Do NOT spawn reviewers in Orca terminals" \
  "SKILL.md: must-survive — do not spawn reviewers in Orca terminals"
assert_contains "$SKILL_MD_TEXT" "No aggregator call in record mode" \
  "SKILL.md: must-survive — no aggregator call when reviewers record findings"
assert_contains "$SKILL_MD_TEXT" "still use a single \`claude -p\` aggregator" \
  "SKILL.md: must-survive — non-recording variants keep exactly one aggregator call"

# The record contract. Each of these is a rule the scripts enforce but the agent must know
# up front, because a reviewer that does not know it wastes a whole run producing text.
assert_contains "$SKILL_MD_TEXT" "rejects a finding with no \`--evidence\`" \
  "SKILL.md: must-survive — a finding with no evidence is rejected"
assert_contains "$SKILL_MD_TEXT" "There is no per-reviewer verdict" \
  "SKILL.md: must-survive — severity decides the verdict, reviewers do not vote"

# ─── The restated dispatcher mechanics are genuinely gone, not just ────────
# shortened — content, not occurrence: the full progress-transcript example
# and the numbered "The dispatcher: 1...7" internals list no longer appear,
# since dispatch.sh already implements and can demonstrate both live.
NO_TRANSCRIPT="yes"
case "$SKILL_MD_TEXT" in
  *"[deep-review] run-id=run-"*) NO_TRANSCRIPT="no" ;;
esac
assert_eq "$NO_TRANSCRIPT" "yes" \
  "SKILL.md: the illustrative stderr transcript was removed, not just trimmed"

NO_STEP_LIST="yes"
case "$SKILL_MD_TEXT" in
  *"Creates a run directory at \`/tmp/deep-review/run-"*) NO_STEP_LIST="no" ;;
esac
assert_eq "$NO_STEP_LIST" "yes" \
  "SKILL.md: the restated dispatcher run-directory mechanics were removed"

# ─── Known issue fixed alongside the slimming: the scripts dispatch.sh ─────
# calls directly (no \`bash\` wrapper — see executable_dispatch.sh's own
# \`"\${SCRIPT_DIR}/collect-context.sh" ...\` invocations) need their
# source-tree executable bit set, or dispatch.sh fails before chezmoi apply
# ever gets a chance to fix the mode. dispatch.sh itself is the direct
# invocation target named in Phase 2 above.
for script in "$DISPATCH" "$COLLECT_CONTEXT" "$REVIEWER" "$AGGREGATE" "$RECORD" "$REPORT" "$SARIF" \
  "$VERIFY_EVIDENCE" "$CHECK_STALE" "$TEST_SIGNALS"; do
  MODE=$(stat -c '%a' "$script" 2>/dev/null || stat -f '%Lp' "$script")
  assert_eq "$MODE" "755" "$(basename "$script"): source-tree executable bit is 755"
done


# ─── record.sh + report.sh: QUESTION, --remark and --check ─────────────────
# A QUESTION reaches the report but never blocks the verdict; a remark is capped so it stays
# pasteable; checklist ticks are counted per persona, and every n/a shows its reason.
RR_DIR=$(mktemp -d)
export DEEP_REVIEW_FINDINGS="${RR_DIR}/findings.jsonl"
"$RECORD" --persona simplicity --category simplicity --severity QUESTION --file app/m.py --line 3 \
  --title "guard on a non-null field?" --evidence "app/models.py:10" \
  --remark "isn't this enforced at DB level? read obj.x directly" 2>/dev/null
mkdir -p "${RR_DIR}/reviewers"; printf 'queries\nmigrations\n' > "${RR_DIR}/reviewers/senior-backend.checklist"
assert_exit 1 "$RECORD" --persona senior-backend --check typo ok "x"
assert_exit 1 "$RECORD" --persona senior-backend --check queries skip "x"
assert_exit 1 "$RECORD" --persona senior-backend --check queries ok ""
assert_eq "$([ -f "${RR_DIR}/checklist.jsonl" ] && echo yes || echo no)" "no" "record.sh: a rejected tick records nothing"
RR_OPEN=$("$RECORD" --persona senior-backend --check queries ok "read app/repo.py" 2>&1)
assert_contains "$RR_OPEN" "items still open: migrations" "record.sh: a tick prints the items still open"
"$RECORD" --persona senior-backend --check migrations na "no migration in the diff" 2>/dev/null
RR_REPORT=$("$REPORT" "$RR_DIR")
assert_contains "$RR_REPORT" "**Verdict: APPROVE**" "report: a QUESTION alone does not block the verdict"
# shellcheck disable=SC2016 # literal backticks in the expected markdown, not a command substitution
assert_contains "$RR_REPORT" '- `app/m.py:3` isn'"'"'t this enforced at DB level?' "report: remarks to post list the file, line and remark"
assert_contains "$RR_REPORT" "- senior-backend: 2 items, 1 ok, 0 finding, 1 n/a" "report: checklist ticks are counted per persona"
# shellcheck disable=SC2016 # literal backticks in the expected markdown
assert_contains "$RR_REPORT" '  - n/a `migrations`: no migration in the diff' "report: every n/a item shows its reason"
"$RECORD" --persona correctness --category correctness --severity LOW --file app/m.py --line 9 \
  --title "low" --evidence "app/m.py:1" 2>/dev/null
assert_contains "$("$REPORT" "$RR_DIR")" "**Verdict: REQUEST_CHANGES**" "report: a LOW beside a QUESTION still requests changes"
assert_exit 1 "$RECORD" --persona x --category simplicity --severity LOW --title t --evidence e \
  --remark "$(printf '%0161d' 0)"
unset DEEP_REVIEW_FINDINGS
rm -rf "$RR_DIR"

# ─── recurring.sh: a finding seen in two earlier runs of the same repo ─────
RECURRING="${ROOT}/dot_claude/skills/deep-review/scripts/executable_recurring.sh"
RC_ROOT=$(mktemp -d)
rc_run() { # rc_run NAME REMOTE TITLE
  mkdir -p "${RC_ROOT}/$1"
  printf '## Repo\n- remote: %s\n' "$2" >"${RC_ROOT}/$1/context.md"
  jq -nc --arg t "$3" '{title:$t, severity:"HIGH"}' >"${RC_ROOT}/$1/findings.jsonl"
}
rc_run run-a git@x:me/app "Service layer raises HttpError for validation"
rc_run run-b git@x:me/app "Repository raises HttpError on validation failure"
rc_run run-c git@x:me/other "Service layer raises HttpError for validation"
rc_run run-now git@x:me/app "Service raises HttpError on validation"
RC_OUT=$("$RECURRING" "${RC_ROOT}/run-now" "$RC_ROOT")
assert_contains "$RC_OUT" "| 2 | HIGH | Service raises HttpError on validation |" \
  "recurring: counts earlier runs of the same repository only"
rc_run run-now git@x:me/app "Checkout button lacks a focus ring"
assert_eq "$("$RECURRING" "${RC_ROOT}/run-now" "$RC_ROOT")" "" "recurring: a new problem prints nothing"
rm -rf "$RC_ROOT"

# ─── record.sh: a persona records at most 3 LOW findings ───────────────────
LOW_FILE="$(mktemp -d)/findings.jsonl"
for n in 1 2 3; do
  "$RECORD" --findings "$LOW_FILE" --persona p --category tests --severity LOW --title "t$n" \
    --evidence e 2>/dev/null
done
assert_exit 1 "$RECORD" --findings "$LOW_FILE" --persona p --category tests --severity LOW \
  --title t4 --evidence e
assert_exit 0 "$RECORD" --findings "$LOW_FILE" --persona q --category tests --severity LOW \
  --title other --evidence e
rm -rf "$(dirname "$LOW_FILE")"

# ─── dispatch.sh: only_when_changed skips a persona; --lens adds a reviewer ─
LENS_REPO=$(mktemp -d)
git -C "$LENS_REPO" init -q -b main
mkdir -p "${LENS_REPO}/.agents/skills/team-review" "${LENS_REPO}/src"
echo "# lens" >"${LENS_REPO}/.agents/skills/team-review/SKILL.md"
echo a >"${LENS_REPO}/src/x.py"
mkdir -p "${LENS_REPO}/web"
echo a >"${LENS_REPO}/web/cart.test.ts"
git -C "$LENS_REPO" add -A
git -C "$LENS_REPO" -c user.email=t@t -c user.name=t commit -qm init
echo b >>"${LENS_REPO}/src/x.py"
# A dry run checks that the CLIs exist and never starts them. CI has neither.
CLI_STUBS=$(mktemp -d)
printf '#!/bin/sh\nexit 1\n' >"${CLI_STUBS}/claude"
cp "${CLI_STUBS}/claude" "${CLI_STUBS}/codex"
chmod +x "${CLI_STUBS}/claude" "${CLI_STUBS}/codex"
PATH="${PATH}:${CLI_STUBS}"
LENS_OUT=$(cd "$LENS_REPO" && "$DISPATCH" default --dry-run --scope HEAD \
  --lens "${LENS_REPO}/.agents/skills/team-review/SKILL.md" 2>/dev/null)
assert_contains "$LENS_OUT" "senior-frontend                no changed file matches" \
  "dispatch: a frontend persona is skipped on a backend-only diff"
assert_contains "$LENS_OUT" "lens-team-review               → claude" \
  "dispatch: --lens adds the repository lens as a Claude reviewer"
assert_contains "$LENS_OUT" ".agents/skills/team-review/SKILL.md" \
  "dispatch: --dry-run lists the repository lenses"
assert_contains "$LENS_OUT" "test-quality                   no changed file matches" \
  "dispatch: test-quality is skipped when no test file changes"
echo b >>"${LENS_REPO}/web/cart.test.ts"
LENS_OUT=$(cd "$LENS_REPO" && "$DISPATCH" default --dry-run --scope HEAD 2>/dev/null)
assert_contains "$LENS_OUT" "test-quality                   → codex" \
  "dispatch: test-quality runs on Codex when a test file changes"
rm -rf "$LENS_REPO"

# ─── test-quality: registered on Codex, owns the mock-boundary rule ────────
PERSONAS_DIR="${ROOT}/dot_claude/skills/deep-review/personas"
DEFAULT_YML="${ROOT}/dot_claude/skills/deep-review/variants/default.yml"
assert_eq "$(yq -r '.personas[] | select(.id == "test-quality") | .runner' "$DEFAULT_YML")" codex \
  "default.yml: test-quality is registered with runner codex"
MOCK_HEADING="Mock only the outermost call to an external service"
assert_eq "$(grep -c "$MOCK_HEADING" "${PERSONAS_DIR}/correctness.md" || true)" 0 \
  "correctness.md: the mock-boundary block moved out"
assert_contains "$(cat "${PERSONAS_DIR}/test-quality.md" 2>/dev/null)" "$MOCK_HEADING" \
  "test-quality.md: owns the mock-boundary block"

# ─── senior-backend: query-cost checklist and backend path regex ───────────
SB_MD=$(cat "${PERSONAS_DIR}/senior-backend.md")
for needle in "**Work per row**" "**Rows read, not rows returned**" "**Where it runs**" \
  "Join and rewrite pass" "deleted_at IS NULL" "distinct=True" "EXPLAIN (ANALYZE, BUFFERS)" \
  "assertNumQueries" "selectinload" "lazy=\"raise\"" "findMany" "generated SQL shape"; do
  assert_contains "$SB_MD" "$needle" "senior-backend.md: names ${needle}"
done
assert_eq "$(grep -c '^- \*\*N+1\*\*' "${PERSONAS_DIR}/senior-backend.md")" 1 \
  "senior-backend.md: one N+1 rule, not a second copy"
QC_MD=$(cat "${ROOT}/dot_claude/skills/_shared/query-check.md")
assert_contains "$QC_MD" "Production sizing" "query-check.md: sizing comes from project docs"
assert_contains "$QC_MD" "shared hit + read" "query-check.md: report compares buffers"
SB_RE=$(yq -r '.personas[] | select(.id == "senior-backend") | .only_when_changed' "$DEFAULT_YML")
for p in apps/api/src/orders.service.ts prisma/schema.prisma src/db/schema.ts drizzle.config.ts \
  packages/core/src/database/client.ts src/repositories/order-repository.ts \
  src/repository/user.repo.js src/models/invoice.ts drizzle/0003_add_orders_index.sql \
  internal/store/queries/orders.sql app/billing/models.py src/users/users.repository.ts \
  src/orders/order.entity.ts src/migration/1700-add.ts; do
  assert_eq "$(grep -cE -- "$SB_RE" <<<"$p" || true)" 1 "senior-backend regex: matches ${p}"
done
# shellcheck disable=SC2016 # the single quotes keep the text literal on purpose
for p in src/components/OrderTable.tsx src/features/orders/OrderList.tsx 'app/routes/orders.$id.tsx' \
  src/features/orders/queries/useOrders.ts src/features/checkout/schema.ts \
  src/hooks/useDatabaseStatus.ts; do
  assert_eq "$(grep -cE -- "$SB_RE" <<<"$p" || true)" 0 "senior-backend regex: skips ${p}"
done

# ─── test-signals.sh: silent without recipes, headed output with them ──────
SIG_REPO=$(mktemp -d)
assert_eq "$("$TEST_SIGNALS" "$SIG_REPO" 2>&1; echo "exit=$?")" "exit=0" \
  "test-signals: no justfile prints nothing and exits 0"
printf 'lint:\n\techo lint-ran\n' >"${SIG_REPO}/justfile"
assert_eq "$("$TEST_SIGNALS" "$SIG_REPO" 2>&1; echo "exit=$?")" "exit=0" \
  "test-signals: a justfile without the recipes prints nothing and exits 0"
printf 'mutate:\n\t@echo survivor-at-app.py:3\ntest-overlap:\n\t@echo overlap-found; exit 1\n' \
  >"${SIG_REPO}/justfile"
SIG_OUT=$("$TEST_SIGNALS" "$SIG_REPO"; echo "exit=$?")
assert_contains "$SIG_OUT" "### just mutate" "test-signals: mutate output has a heading"
assert_contains "$SIG_OUT" "survivor-at-app.py:3" "test-signals: mutate output is included"
assert_contains "$SIG_OUT" "overlap-found" "test-signals: a failing recipe still shows its output"
assert_contains "$SIG_OUT" "exit=0" "test-signals: a failing recipe does not fail the script"
rm -rf "$SIG_REPO"

# ─── test-signals.sh: the ub-mode gates, with stub crapper and dryer ───────
UB_REPO=$(mktemp -d); UB_BIN=$(mktemp -d)
# shellcheck disable=SC2016 # the single quotes keep the text literal on purpose
printf '#!/bin/sh\nmkdir -p .metrics; echo new > .metrics/crap.edn; echo crapper-ran "$@"; echo "safepath=$PYTHONSAFEPATH"\n' >"${UB_BIN}/crapper"
# shellcheck disable=SC2016 # the single quotes keep the text literal on purpose
printf '#!/bin/sh\nmkdir -p .metrics; echo new > .metrics/dry.edn\nprintf "DUPLICATE score=0.91\\n  app.py:1-9\\n  lib/old.py:4-12\\nDUPLICATE score=0.85\\n  lib/a.py:1-5\\n  lib/b.py:1-5\\n"\n' >"${UB_BIN}/dryer"
chmod +x "${UB_BIN}/crapper" "${UB_BIN}/dryer"
ub() { PATH="${UB_BIN}:/usr/bin:/bin" "$TEST_SIGNALS" "$UB_REPO" "$@"; echo "exit=$?"; }
touch "${UB_REPO}/app.py" "${UB_REPO}/README.md"
assert_eq "$(ub HEAD README.md)" "exit=0" "test-signals: no changed source file runs no ub-mode tool"
UB_OUT=$(ub HEAD "$(printf 'app.py\ngone.py')")
assert_contains "$UB_OUT" "crapper-ran --no-coverage ./app.py" "test-signals: crapper runs without coverage on the changed files that exist"
assert_contains "$UB_OUT" "safepath=1" "test-signals: the Python tools cannot import modules from the reviewed tree"
assert_contains "$UB_OUT" "app.py:1-9" "test-signals: dryer keeps a pair that touches a changed file"
assert_eq "$(grep -c "lib/a.py" <<<"$UB_OUT" || true)" 0 "test-signals: dryer drops a pair that touches no changed file"
assert_eq "$([ -e "${UB_REPO}/.metrics" ] && echo left || echo removed)" "removed" \
  "test-signals: the .metrics folder the tools created is removed"
mkdir -p "${UB_REPO}/.metrics"; echo old >"${UB_REPO}/.metrics/crap.edn"
UB_OUT=$(DEEP_REVIEW_RUN_TEST_SIGNALS=1 ub HEAD app.py)
assert_contains "$UB_OUT" "crapper-ran ./app.py" "test-signals: the opt-in runs crapper with coverage"
assert_eq "$(cat "${UB_REPO}/.metrics/crap.edn")" "old" "test-signals: a metrics file that was there is put back"
assert_eq "$([ -e "${UB_REPO}/.metrics/dry.edn" ] && echo left || echo removed)" "removed" \
  "test-signals: a metrics file the tools created is removed"
assert_eq "$(ub PR-7 app.py)" "exit=0" "test-signals: PR scope runs no ub-mode tool"
rm -rf "$UB_REPO" "$UB_BIN"

# ─── security-signals.sh: stub scanners on a private PATH ──────────────────
SEC_REPO=$(mktemp -d); SEC_BIN=$(mktemp -d)
for t in gitleaks semgrep checkov conftest; do
  printf '#!/bin/sh\necho %s-ran "$@"\n' "$t" >"${SEC_BIN}/${t}"
done
printf '#!/bin/sh\necho semgrep-failed; exit 3\n' >"${SEC_BIN}/semgrep-fail"
chmod +x "${SEC_BIN}/gitleaks" "${SEC_BIN}/semgrep" "${SEC_BIN}/checkov" "${SEC_BIN}/conftest" "${SEC_BIN}/semgrep-fail"
# Only the stubs and the system folders are on PATH, so no real scanner runs. Without
# gtimeout or timeout there, the script uses its perl fallback.
SEC_PATH="${SEC_BIN}:/usr/bin:/bin"
sec() { PATH="$SEC_PATH" "$SEC_SIGNALS" "$SEC_REPO" "$@"; echo "exit=$?"; }
touch "${SEC_REPO}/README.md" "${SEC_REPO}/app.py" "${SEC_REPO}/Dockerfile" "${SEC_REPO}/go.mod" "${SEC_REPO}/main.go"
assert_eq "$(sec HEAD README.md </dev/null)" "exit=0" \
  "security-signals: no applicable file and no diff prints nothing and exits 0"
SEC_OUT=$(sec HEAD "$(printf 'app.py\nDockerfile\nmain.go\ngone.py')" <<<"+token")
assert_contains "$SEC_OUT" "## Security signals" "security-signals: output has the section heading"
assert_contains "$SEC_OUT" "gitleaks-ran stdin" "security-signals: gitleaks scans the diff"
assert_contains "$SEC_OUT" "semgrep-ran scan --config p/default --metrics off --quiet --disable-nosem -- ${SEC_REPO}/app.py" \
  "security-signals: semgrep runs on the changed source files that exist"
assert_eq "$(grep -c "gone.py" <<<"$SEC_OUT" || true)" 0 "security-signals: a deleted file is not scanned"
assert_contains "$SEC_OUT" "--skip-download --quiet --compact -f ${SEC_REPO}/Dockerfile" "security-signals: checkov runs on a Dockerfile"
assert_contains "$SEC_OUT" "--ignore-gitleaks-allow" "security-signals: gitleaks ignores allow comments of the change"
assert_eq "$(grep -c "checkov-ran --config-file ${SEC_REPO}" <<<"$SEC_OUT" || true)" 0 \
  "security-signals: checkov reads no configuration from the repository"
assert_contains "$SEC_OUT" "Not installed, so not run (a coverage gap): gosec govulncheck" \
  "security-signals: an applicable scanner that is missing is listed"
SEC_OUT=$(sec PR-7 "app.py" <<<"+token")
assert_contains "$SEC_OUT" "gitleaks-ran stdin" "security-signals: PR scope runs gitleaks on the diff"
assert_eq "$(grep -c "semgrep-ran" <<<"$SEC_OUT" || true)" 0 "security-signals: PR scope does not scan files on disk"
assert_contains "$SEC_OUT" "only gitleaks ran" "security-signals: PR scope says why"
mv "${SEC_BIN}/semgrep-fail" "${SEC_BIN}/semgrep"
SEC_OUT=$(sec HEAD "app.py" </dev/null)
assert_contains "$SEC_OUT" "semgrep-failed" "security-signals: a failing scanner still shows its output"
assert_contains "$SEC_OUT" "exited with 3" "security-signals: a failing scanner reports its status"
assert_contains "$SEC_OUT" "exit=0" "security-signals: a failing scanner does not fail the script"
printf '#!/bin/sh\nsleep 5\n' >"${SEC_BIN}/semgrep"; chmod +x "${SEC_BIN}/semgrep"
SEC_OUT=$(DEEP_REVIEW_SIGNAL_TIMEOUT=1 sec HEAD "app.py" </dev/null)
assert_contains "$SEC_OUT" "exit=0" "security-signals: a scanner that times out does not fail the script"
mkdir -p "${SEC_REPO}/policy"; touch "${SEC_REPO}/.gitleaks.toml"
SEC_OUT=$(sec HEAD "$(printf 'Dockerfile\n.gitleaks.toml')" </dev/null)
assert_eq "$(grep -c "conftest-ran" <<<"$SEC_OUT" || true)" 0 "security-signals: repository policies do not run by default"
assert_contains "$SEC_OUT" "DEEP_REVIEW_RUN_REPO_POLICIES=1" "security-signals: the skipped policies say how to opt in"
assert_contains "$SEC_OUT" "edits scanner configuration: .gitleaks.toml" "security-signals: a changed scanner configuration is named"
SEC_OUT=$(DEEP_REVIEW_RUN_REPO_POLICIES=1 sec HEAD "Dockerfile" </dev/null)
assert_contains "$SEC_OUT" "conftest-ran test --policy ${SEC_REPO}/policy" "security-signals: the opt-in runs the policies"
rm -rf "$SEC_REPO" "$SEC_BIN"

# ─── collect-context.sh: server code inside a web app is Backend ───────────
CC_REPO=$(mktemp -d); CC_RUN=$(mktemp -d)
(
  cd "$CC_REPO" && git init -q -b main && git -c user.name=t -c user.email=t@t commit -q --allow-empty -m base
  mkdir -p apps/web/src/server/services apps/web/src/components/api app/billing src/lib
  touch apps/web/src/server/services/invoice.service.ts apps/web/src/components/api/Table.tsx \
    app/billing/models.py src/lib/format.ts
  git add -A && git -c user.name=t -c user.email=t@t commit -q -m change
  "$COLLECT_CONTEXT" "$CC_RUN" "HEAD~1...HEAD" >/dev/null 2>&1
)
CC_OUT=$(awk '/^### Backend/{s="B"} /^### Frontend/{s="F"} /^### Proto/{s=""} s && /^  - /{print s $0}' "${CC_RUN}/context.md")
assert_contains "$CC_OUT" "B  - apps/web/src/server/services/invoice.service.ts" "collect-context: a server service in a web app is Backend"
assert_contains "$CC_OUT" "B  - app/billing/models.py" "collect-context: a Python file is Backend"
assert_contains "$CC_OUT" "F  - apps/web/src/components/api/Table.tsx" "collect-context: a component under api/ stays Frontend"
assert_contains "$CC_OUT" "F  - src/lib/format.ts" "collect-context: other TypeScript stays Frontend"
rm -rf "$CC_REPO" "$CC_RUN"

# ─── reviewer.sh: findings that never reach the run's file fail the reviewer ─
RV_RUN=$(mktemp -d); RV_BIN=$(mktemp -d)
mkdir -p "${RV_RUN}/reviewers"
echo "persona prompt" > "${RV_RUN}/reviewers/correctness.prompt.md"
echo "context" > "${RV_RUN}/context.md"
# A fake codex: it records $FAKE_RECORDED findings through the environment it received,
# writes $FAKE_MSG as its final message, and logs its arguments.
cat > "${RV_BIN}/codex" <<FAKE
#!/usr/bin/env bash
printf '%s\n' "\$@" > "${RV_RUN}/codex.args"
out=""; prev=""
for a in "\$@"; do [ "\$prev" = "--output-last-message" ] && out="\$a"; prev="\$a"; done
n=\${FAKE_RECORDED:-0}
while [ "\$n" -gt 0 ]; do
  echo '{"persona":"correctness","title":"t"}' >> "\$DEEP_REVIEW_FINDINGS"; n=\$((n - 1))
done
printf '%s\n' "\$FAKE_MSG" > "\$out"
FAKE
chmod +x "${RV_BIN}/codex"
rv() { : > "${RV_RUN}/findings.jsonl"
  PATH="${RV_BIN}:$PATH" DEEP_REVIEW_FINDINGS="${RV_RUN}/findings.jsonl" FAKE_RECORDED="$1" FAKE_MSG="$2" \
    "$REVIEWER" codex correctness "$RV_RUN" 30 >/dev/null 2>"${RV_RUN}/err"; echo $?; }
assert_eq "$(rv 2 'done: 2 finding(s)')" 0 "reviewer.sh: claimed and recorded counts match, so it passes"
assert_contains "$(cat "${RV_RUN}/codex.args")" "shell_environment_policy.set.DEEP_REVIEW_FINDINGS=\"${RV_RUN}/findings.jsonl\"" \
  "reviewer.sh: codex gets DEEP_REVIEW_FINDINGS again through its shell policy"
assert_eq "$(rv 0 'done: 2 finding(s)')" 3 "reviewer.sh: findings lost on the way fail the reviewer"
assert_contains "$(cat "${RV_RUN}/err")" "FAIL: reported 2 finding(s), recorded 0" "reviewer.sh: the failure names both counts"
assert_eq "$(rv 0 '')" 3 "reviewer.sh: an empty final message fails the reviewer"
assert_eq "$(rv 0 'done: 0 finding(s)')" 0 "reviewer.sh: a clean review with zero findings passes"
printf 'empty-null\nraces\n' > "${RV_RUN}/reviewers/correctness.checklist"
echo '{"persona":"correctness","id":"races","status":"ok","note":"n"}' > "${RV_RUN}/checklist.jsonl"
assert_eq "$(rv 0 'done: 0 finding(s)')" 3 "reviewer.sh: an open checklist item fails the reviewer"
assert_contains "$(cat "${RV_RUN}/err")" "FAIL: checklist items not ticked: empty-null" "reviewer.sh: the failure names the open items"
echo '{"persona":"correctness","id":"empty-null","status":"na","note":"n"}' >> "${RV_RUN}/checklist.jsonl"
assert_eq "$(rv 0 'done: 0 finding(s)')" 0 "reviewer.sh: a fully ticked checklist passes"
rm -rf "$RV_RUN" "$RV_BIN"

# ─── Personas and brief: the coverage a missed external review exposed ─────
assert_contains "$(cat "${ROOT}/dot_claude/skills/deep-review/personas/security.md")" "## Tenant and account isolation" \
  "security: checks the scope keys on every query path"
assert_contains "$(cat "${ROOT}/dot_claude/skills/deep-review/personas/senior-backend.md")" "**Shared pools and admission.**" \
  "senior-backend: checks pool admission and a whole-operation deadline"
assert_contains "$(cat "${ROOT}/dot_claude/skills/deep-review/personas/correctness.md")" "A display label used as an identity" \
  "correctness: checks labels used as keys"
assert_contains "$(cat "${ROOT}/dot_claude/skills/deep-review/personas/project-fit.md")" "per-branch or per-task artifact" \
  "project-fit: checks required artifacts the diff cannot show"
while IFS= read -r pf; do
  # shellcheck disable=SC2016 # backticks are literal Markdown in the sed patterns
  PF_IDS=$(sed -n '/^## Required checklist/,$p' "$pf" | sed -nE 's/^- \[ \] `([a-z0-9-]+)`.*/\1/p')
  assert_eq "$([ "$(echo "$PF_IDS" | grep -c .)" -ge 3 ] && echo yes || echo no)" "yes" "$(basename "$pf"): has a required checklist"
  assert_eq "$(echo "$PF_IDS" | sort | uniq -d)" "" "$(basename "$pf"): checklist ids are unique"
done < <(find "${ROOT}/dot_claude/skills/deep-review/personas" -name '*.md' | sort)
SIMPLICITY_MD=$(cat "${ROOT}/dot_claude/skills/deep-review/personas/simplicity.md")
assert_contains "$SIMPLICITY_MD" "**A nested ternary. It is forbidden.**" "simplicity: forbids nested ternaries"
assert_contains "$SIMPLICITY_MD" "**Repetition across siblings.**" "simplicity: flags repetition across siblings"
assert_contains "$(cat "${ROOT}/dot_claude/skills/deep-review/personas/architecture.md")" "## 5. Concept placement and design patterns" \
  "architecture: proposes a pattern for variants that share a lifecycle"
assert_contains "$(cat "${ROOT}/dot_claude/skills/deep-review/personas/project-fit.md")" "A file over about 500 lines that holds more than one unrelated concept" \
  "project-fit: proposes a split by concept for a large file"
assert_contains "$(cat "$DISPATCH")" "**Tick the required checklist.**" "brief: reviewers tick every checklist item"
assert_contains "$(cat "$DISPATCH")" "**Verify claims about another system.**" \
  "brief: reviewers verify claims about another system at its source"
# shellcheck disable=SC2016 # the literal variable name is what the brief must contain
assert_contains "$(cat "$DISPATCH")" '--findings ${FINDINGS_FILE}' \
  "brief: the record command names the findings file"

# ─── report.sh: a failed reviewer blocks APPROVE and is listed ─────────────
RP_DIR=$(mktemp -d); : > "${RP_DIR}/findings.jsonl"
printf 'security\tcodex\tfailed after 40s (reported 2 finding(s), recorded 0)\nsimplicity\tclaude\tok\n' \
  > "${RP_DIR}/status.tsv"
RP_OUT=$("$REPORT" "$RP_DIR")
assert_contains "$RP_OUT" "**Verdict: INCOMPLETE**" "report: no findings with a failed reviewer is INCOMPLETE"
assert_contains "$RP_OUT" "- security (codex): failed after 40s (reported 2 finding(s), recorded 0)" \
  "report: an empty report still lists the failed reviewer"
printf 'security\tcodex\tok\n' > "${RP_DIR}/status.tsv"
assert_contains "$("$REPORT" "$RP_DIR")" "**Verdict: APPROVE**" "report: no findings with every reviewer ok is APPROVE"
printf 'security\tcodex\tok\nsenior-backend\t-\tskipped: no changed file matches \\.py$\n' > "${RP_DIR}/status.tsv"
assert_contains "$("$REPORT" "$RP_DIR")" "**Verdict: APPROVE**" \
  "report: a persona that only_when_changed skipped does not block APPROVE"
printf 'security\tcodex\tok\natlassian\t-\tskipped: requires_mcp atlassian is not connected\n' > "${RP_DIR}/status.tsv"
assert_contains "$("$REPORT" "$RP_DIR")" "**Verdict: INCOMPLETE**" \
  "report: a persona skipped for another reason still blocks APPROVE"
rm -rf "$RP_DIR"

# ─── call-signals.py: literal None and positional arguments on added lines ───
CS_REPO=$(mktemp -d)
git -C "$CS_REPO" init -q
printf 'def price(a, b, c, d):\n    return a\n' > "${CS_REPO}/svc.py"
git -C "$CS_REPO" add . && git -C "$CS_REPO" -c user.email=t@t -c user.name=t commit -qm base
cat >> "${CS_REPO}/svc.py" <<'PY'
def place(data):
    price(1, 2, 3, 4)
    quote(local_pickup_at=None)
    quote(local_pickup_at=None)  # none: a quote never ships to a pickup center
    return data.contact or None
PY
git -C "$CS_REPO" -c user.email=t@t -c user.name=t commit -qam change
CS_OUT=$(python3 -I "$(dirname "$0")/../scripts/call-signals.py" "$CS_REPO" HEAD~1)
assert_contains "$CS_OUT" "svc.py:5 passes \`local_pickup_at=None\`" "call-signals: flags a literal None argument"
assert_contains "$CS_OUT" "svc.py:4 call with 4 positional arguments" "call-signals: flags 4 positional arguments"
assert_contains "$CS_OUT" "svc.py:7 \`or None\` fallback" "call-signals: flags an or-None fallback"
assert_eq "$(grep -c "svc.py:6" <<<"$CS_OUT")" "0" "call-signals: skips a line with a none: reason"
assert_eq "$(grep -c "svc.py:1 " <<<"$CS_OUT")" "0" "call-signals: ignores a signature the diff did not change"
printf 'def draft(a):\n    quote(local_pickup_at=None)\n' > "${CS_REPO}/new.py"
assert_contains "$(python3 -I "$(dirname "$0")/../scripts/call-signals.py" "$CS_REPO" HEAD)" \
  "new.py:2 passes" "call-signals: sees an untracked file an implementer has not committed"
rm -rf "$CS_REPO"

assert_summary
