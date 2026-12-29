# Enforcement Gaps Implementation Plan

**Goal:** The personal agent gates refuse proof that does not exist, work in Codex, and run in CI.

**Architecture:** Tighten `evidence-check.sh`, wire two existing guards into Codex, and run every shell test from one script.

**Tech Stack:** bash, awk, chezmoi templates, GitHub Actions.

**Step file:** /Users/barsotti/.claude/simple-plan-runs/20261229-gates/chain.md

## Global Constraints
- The repository is public. Add no work names and no company data.
- Do not apply `~/.codex/hooks.json` from the template.
- Do not loosen or delete a test to make it pass.

## Non-goals
- Phases 2 and 3 of the handoff. A new receipt format.
- Codex Stop gates: `pr-open-gate.sh` reads the Claude transcript format.
- The `--no-verify` text in the dormant `crew` skill.

## Tasks

### Task 1: Evidence check
**Files:** `dot_claude/skills/_shared/executable_evidence-check.sh`; test `dot_claude/skills/_shared/tests/executable_test-evidence-check.sh`; `dot_claude/skills/ship-it/references/proofs.md`.
- A `qa` or `review` row with result `pass` cites a non-empty local file. The path is absolute, or relative to the folder of the TSV. The file holds the id and the short HEAD SHA.
- A `command` proof that is only `true`, `:`, `exit 0`, `echo` or `printf` fails.
- A duplicated id in the map or in the TSV fails.
- A deferral quote holds at least one letter or digit.
- One negative test for each rule, and one passing case.

### Task 2: Codex guards
**Files:** `dot_codex/private_hooks.json.tmpl`; test `dot_claude/hooks/tests/executable_test-guards.sh`.
- Add `pr-create-guard.sh` and `test-run-guard.sh` to the Codex `PreToolUse` `Bash` matcher.
- The test fails when a guard of the list is missing from a template, and runs each guard with a Codex payload and a non-shell payload.

### Task 3: One test entrypoint and a green lint
**Files:** `.github/test-scripts/run-shell-tests.sh`, `justfile`, `.github/workflows/ci.yml`, the stale assertions in the deep-plan and deep-execute tests.
- The runner runs every tracked `*/tests/*test*.sh` file and exits 1 on any failure.
- `just test-deep-pipeline` calls the runner.
- Shellcheck runs with `-S warning`.

### Task 4: QA skip wording
**Files:** `dot_claude/skills/ship-it/SKILL.md`.
- An unreachable environment is not a QA pass. The PR opens as a draft and lists QA as not run.

## Evidence map
| id | covers | proof | kind |
|---|---|---|---|
| R-001 | artifact binding | bash dot_claude/skills/_shared/tests/executable_test-evidence-check.sh | command |
| R-002 | no-op, duplicate, deferral | bash dot_claude/skills/_shared/tests/executable_test-evidence-check.sh | command |
| R-003 | Codex guards | bash dot_claude/hooks/tests/executable_test-guards.sh | command |
| R-004 | one entrypoint | bash .github/test-scripts/run-shell-tests.sh | command |
| R-005 | QA skip is not a pass | grep -q 'not a QA pass' dot_claude/skills/ship-it/SKILL.md | command |
| R-006 | lint green | just shellcheck | command |
| EC-002 | non-shell payload passes the guards | bash dot_claude/hooks/tests/executable_test-guards.sh | command |
| EC-003 | no new demand without qa rows | bash dot_claude/skills/_shared/tests/executable_test-evidence-check.sh | command |
