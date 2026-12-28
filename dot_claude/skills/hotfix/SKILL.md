---
name: hotfix
description: Use when invoked via /hotfix, or when the user asks to fix a bug fast with only the steps that matter ("modo hotfix", "corrige rápido esse bug"). Understand the defect, reproduce it with a test that must fail first, fix, one quick review, the QA the user picks at the start (environment prepared in parallel), and /ship-it in fast mode. For a new feature use /quick or simple-plan.
---

# hotfix

Fix one defect fast. The user asked for this path: "um comando meio hotfix ou algo assim pra
nao ter todas as etapas, mas pelo menos as importantes". Running `/hotfix` is the user's
request to skip the steps below. Quote that line as the skip reason when a skill asks.

**Delegate mode is the default.** Read `~/.claude/skills/_shared/delegate.md` first. It answers every question and gate of this skill for the user, unless the user asked for the interactive mode ("interativo", "espera por mim", `--interactive`).

**Dropped:** grill, brainstorm, plan-reviewer rounds, blindspot, shed-light, the Plannotator
gate, `/goal`, the `/deep-review` panel, `qa-ui`, the demo, the run report and the codex PR
reviewer.

**Kept:** the root cause, a red test before the fix, one reviewer, the QA the user chose, a
passing proof for each requirement at HEAD, and the PR through `/ship-it`. The AI never says
the defect is fixed before the `proof` step passes.

Unlike `/quick`, a hotfix may touch business code (billing, orders, permissions). The red test
and the reviewer carry that risk. A fix that needs a migration, a data repair or a new
contract is not a hotfix: stop and route it with `~/.claude/skills/_shared/plan-routing.md`.

## 1. Setup

```bash
RUN_DIR=~/.claude/hotfix-runs/$(date +%Y%m%d-%H%M%S)
mkdir -p "$RUN_DIR"
W=~/.claude/skills/_shared/workflow.sh
$W init "$RUN_DIR/chain.md" hotfix --project "$PWD" --plan "$RUN_DIR/plan.md"
```

Fetch the base and branch from it. Keep up with the base as `after-approval.md` section
"Keep up with the base" says.

## 2. Understand

Use `superpowers:systematic-debugging`. Read the report, the ticket or the thread, and the code
path end to end. Find every caller of the function you will change. Write
`$RUN_DIR/problem.md` in 10 lines or fewer:

- what happens, with one concrete case;
- what must happen instead;
- the root cause, as `file:line` and one sentence;
- the smallest fix at the root cause.

Before you design a retry or a recovery path, find why the first call failed, such as a
timeout that is shorter than the real call. Try the change of a timeout or a setting first.
Take each status, error and timing of an external system from a real example, never from
memory (`_shared/implementer-rules.md`, rule 37a).

Mark `understand` done with the path.

## 3. One question, then the user waits no more

Write `$RUN_DIR/acceptance.md` in the short form of `~/.claude/skills/_shared/acceptance.md`:
one requirement per wrong behavior, each with one Given/When/Then, and the edge cases. Then
ask the user once, in one message:

1. Confirm the problem, the root cause and the expected behavior (show `problem.md` and the
   acceptance).
2. Which QA? Give the options and recommend one:
   - **none**: the red test and the focused tests are enough;
   - **qa-business** on the affected flow only, against the environment the user names;
   - **manual**: the user tests on the PR's environment.

   Recommend **qa-business** when the fix touches billing, an order or a permission. Hotfix
   allows such fixes, and a red test alone does not prove the business flow.
3. Human review in Lynceus before the PR, yes or no. Recommend yes.

Record the QA choice and the Lynceus choice in `$RUN_DIR/decisions.md`. Mark `acceptance`
done with `user approved: <their words>`. This is the only wait.

**When the answer is qa-business, prepare the environment now, in parallel.** Start one
worker that brings the environment up and keeps it open while you build:

- **In Orca:** an Orca worker, as `~/.claude/skills/_shared/orca-workers.md` describes.
- **Claude Code outside Orca:** `Agent(subagent_type="qa-business", run_in_background=true)`.
- **Codex outside Orca:** a second Codex session in a terminal the user can see.

Its brief: start the environment the project uses, run the preflight of `after-approval.md`
section 3 for the affected flow only, build the shared test data, write
`$RUN_DIR/qa/env.md` with the URL, the personas and the fixture ids, then wait for the HEAD to
test. It never edits code.

## 4. Red: the test fails first

Write the test that reproduces the defect, at the lowest layer that shows it. Run it before any
fix, through `~/.local/bin/test-local`, and keep the output:

```bash
~/.local/bin/test-local <runner> <test file or node id> >"$RUN_DIR/red.log" 2>&1; echo "exit=$?" >>"$RUN_DIR/red.log"
$W done "$RUN_DIR/chain.md" red "$RUN_DIR/red.log"
```

The `red` step refuses a test that passes, a run with no test, and a test that fails to load.
The test must fail on the wrong behavior. Do not write fix code before this step is done.

**A visual or flow bug also gets a "before" recording.** Check out the commit that still has the
bug. Run the real flow headless, with `agent-browser` and no visible window. Record a video and a
screenshot of the wrong screen as `$RUN_DIR/qa/before.webm` and `before.png`. When the bug does not
reproduce, write the steps you tried in `decisions.md` and do not fix it blind.

## 5. Fix

Change the code at the root cause, with the least code. Run the red test again: it passes.
Run the focused tests of the changed files and the type checker on them. Commit with a
Conventional Commit message (`fix(<scope>): ...`). Mark `fix` done with the SHA and the test
result.

Write `$RUN_DIR/plan.md` with `## Goal` and `## Evidence map`
(`~/.claude/skills/_shared/spec-evidence.md` section 4): each accepted id and the test that
proves it.

## 6. Review

One `quick-reviewer` pass, as `/quick` step 4 describes
(`~/.claude/skills/quick/SKILL.md`). Skip the risk-script sentence and the layer-table
sentence of that step: the risk script stops on billing, order and permission diffs, which
hotfix allows. Two rounds at most. Mark `review` done with
`"<HEAD short sha>: <n> blocking found, <n> fixed, 0 open"`.

## 7. QA

- **none**: `$W skip "$RUN_DIR/chain.md" qa "user chose no QA: <their words>"`.
- **manual**: `$W skip "$RUN_DIR/chain.md" qa "user tests on the PR: <their words>"`.

In delegate mode (`_shared/delegate.md`) there are no user words. Write
`delegated: <recommended option>` as the reason, and take the recommended option of step 3.
- **qa-business**: send HEAD to the environment worker. It runs the scenarios of the
  acceptance only, with a budget of 30 minutes, and writes a report with `GO` or `NO-GO` at
  HEAD. A failure goes back to step 5 with a new red test. Mark `qa` done with the report.

For a visual or flow bug, record "after" on the fixed commit with the same steps, viewport and
data: `$RUN_DIR/qa/after.webm` and `after.png`. This recording is required even when the user chose
no other QA. Post the "before" and "after" recordings in the PR, each with its commit sha.

## 8. Proof and PR

1. Run each proof of the Evidence map at HEAD. Write `$RUN_DIR/evidence.tsv` as
   `~/.claude/skills/ship-it/references/proofs.md` says, then
   `$W done "$RUN_DIR/chain.md" proof "$RUN_DIR/evidence.tsv"`.
2. When the user chose Lynceus, present HEAD with the `lynceus:review` skill and act on the
   feedback. Otherwise write `Lynceus skipped: "<their words>"` in `decisions.md`. In delegate mode write `Lynceus deferred: delegate mode` instead (`_shared/delegate.md`).
3. Run `/ship-it --no-codex --plan "$RUN_DIR/plan.md"`. Its chain gate accepts the hotfix
   review, the `qa` step and the `proof` step. Mark `pr` done with the PR URL.
4. Report in 5 lines or fewer: the PR, the root cause, the red test, the QA result, the open
   risks.

**A defect of timing or of a vendor error on money or an order needs a replay.** Run it in the
test mode of the vendor, with the same failure injected. Run the base and the branch side by
side, to the final state: the queue, the next pass and the leftover records. The red test and
`manual` QA do not replace it. When the test mode is not available, record that under `## Open`.

## Static detail or changed flow?

Before you capture evidence, ask: does this change a flow, or is it a static detail?

- **Static detail** (copy, layout, style, a new field or element): attach a before and an after screenshot of the same screen and data. Annotate the after image with the `annotated-screenshots` skill and mark the new element with a dashed outline (`"dashed": true` in `spec.json`).
- **Changed flow** (a new step, state or interaction): attach a recording of the whole path, and an annotated screenshot of the new element.
- **Bug**: attach the before and the after of the same steps and data. Mark the wrong element in the before image and the fixed element in the after image.
- The new or fixed element is the focus of the image. Crop to it plus some context, and never leave it unmarked.
