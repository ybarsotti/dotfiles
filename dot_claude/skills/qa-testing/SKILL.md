---
name: qa-testing
description: "Test like a QA — not just 'does it work?'. Turns a feature test into four lenses: verify requirements, hunt defects, explore what nobody wrote down, and judge it as a real user. Two modes: (1) PLAN — given a refined plan/handoff, generate test scenarios + QA questions before any code runs; (2) EXECUTE — run the lenses against a live env, verify every side effect in every system, and deliver findings + a GO/NO-GO release verdict. Use when asked to 'test this feature', 'QA this', 'generate test scenarios', or for staging/release validation, smoke or regression testing, UAT (user acceptance testing), exploratory testing — or before calling a feature done. Self-contained: no external files, no other skills required."
allowed-tools:
  - Read
  - Write
  - Bash
  - Grep
  - Glob
  - AskUserQuestion
metadata:
  argument-hint: "[plan|execute] <feature/plan/handoff, env + credentials for execute>"
  tags:
    - qa
    - testing
    - exploratory-testing
    - test-design
    - staging
    - release-validation
  type: private
  origin: internal
  version: "1.1.0"
  author: "Adriano Saadeh"
---

# /qa-testing — Test like a QA

A developer's AI tests to **confirm the feature works**. A QA tests to answer four different questions, one lens at a time. This skill makes the AI do the latter. It is fully self-contained: everything it needs is in this folder.

> Founding case: two AIs tested the same feature. One had DB access, log access and cloud credentials — and reported all green. The other had only a browser and these instructions — and found a silent dual-write divergence that printed shipping labels with the wrong address. The difference was not tooling. It was the questions asked.

## Read first

- `references/test-lenses.md` — the four lenses + the two disciplines + the charter playbook (how to derive scenarios), with their theoretical grounding (Myers, Bach/Bolton, Kaner, Hendrickson, Dijkstra).
- `references/test-design-techniques.md` — the four formal techniques (equivalence partitioning, boundary value analysis, decision tables, state transition) and the requirement shapes that trigger each.
- `references/testability-check.md` — the six testability dimensions for grading whether a spec/plan is testable as written (Plan mode, step 0).
- `references/report-template.md` — session log, findings format, severity definitions, GO/NO-GO verdict table.

## Pick the mode

**MODE 1 — PLAN** (no running app needed): input is a refined plan, spec, or dev handoff. Output is (a) a testability verdict on the spec itself — is each requirement testable as written? — and (b) the test plan: scenarios per lens + open QA questions. Run this right after planning is done — the cheapest bug is the one killed in the plan.

**MODE 2 — EXECUTE** (running app + credentials needed): exercise the feature through the four lenses, verify side effects, log everything, classify findings, end with the release verdict. If a Mode-1 plan exists, use it as the script; otherwise generate it first (Mode 1 is always step one of Mode 2).

---

## MODE 1 — Assess the spec, then generate the test plan

0. **Testability check first** (`references/testability-check.md`): grade every requirement on the six dimensions (is "correct" defined? is the outcome observable? can preconditions be set up? are states/limits/combinations enumerated? is the ground stable? can it be tested in isolation?). Grade `✅ / ⚠️ needs clarification / ❌ not testable as written` — an untestable requirement is a defect in the requirement, caught at the cheapest moment. The spec verdict opens the output.
1. **Ingest** the plan/handoff. List every explicit claim ("X should happen when Y") — these become the *Requirements lens* scenarios. Treat every ✅ or "already tested" in the document as an **unverified claim** to re-verify, not a fact.
   While listing, scan each requirement's SHAPE and apply the matching formal technique from `references/test-design-techniques.md`: input with a domain/limit → equivalence partitioning + boundary values · rule with combined conditions → decision table · entity with a lifecycle → state-transition matrix (the action under test in EVERY state, valid AND invalid transitions). Name the technique used so the human can audit the derivation.
2. **Derive charters for the other three lenses** using the playbook in `references/test-lenses.md`:
   - Defect-hunting: dual-writes, races, idempotency, stale forms, guards bypassed via API, format-valid-but-semantically-wrong inputs, status-transition matrix.
   - Exploration: what the document does NOT say — adjacent entities (subscriptions? imports? other entry points?), boundary moments (just-created, just-cancelled), excluded scopes to confirm excluded.
   - Real-user: who actually uses this screen? Walk their moment (mid-call support agent, rushed warehouse operator). Error messages, stale states, confusing labels.
3. **Write the open QA questions** — anything the plan cannot answer ("what happens if system B rejects what system A accepted?"). Unanswerable = missing requirement; say so.
4. **Output** — use exactly this skeleton (single markdown file or message):

```markdown
# Test plan — <feature> — <date>
## Spec testability verdict          ← overall grade + per-requirement ✅/⚠️/❌ with the resolving question
## Explicit claims (Lens 1)          ← every "X should happen" from the plan, numbered
## Scenarios by lens                  ← priority P0 first (P0 = money/data integrity; P1 = broken flow w/ workaround; P2 = cosmetic/UX)
### Lens 2 — defect hunting
### Lens 3 — exploration
### Lens 4 — real user
## Test data needed                   ← per scenario; who can provide it
## Open QA questions                  ← what the plan cannot answer (numbered Q1..Qn)
## Untestable until…                  ← scenario → what is missing (env, data, access)
```

## MODE 2 — Execute

**Pre-flight (do not skip):**
- **Set the depth by risk** (unless the human specified it): judge the feature's blast radius — money, customer data, anything that prints/ships/charges → all four lenses, full charter matrix; low-risk internal screens → lenses 1+4 may suffice. **Declare the chosen depth and its rationale at the top of the report** so the human can override it.
- Confirm the target env is a test/staging env and which build is deployed. If the env just deployed, wait for the rollout to settle — testing mid-rollout manufactures false findings.
- Confirm credentials are available via environment variables or a local gitignored file — never paste secrets into chat, prompts, or logs.
- Confirm test-data policy with the human: which accounts/orders may be modified or destroyed, and whether to revert changes or leave them for inspection.
- Browser automation: use whatever the environment provides (agent-browser, Playwright, MCP browser — none is required by this skill). If no automation exists, run the scenarios by guiding the human step-by-step and collecting their screenshots.

**Execution loop (per scenario):**
1. Capture the **before** state (screenshot / recorded values) — in every system you can reach, not just the UI you drive.
2. Act.
3. **Verify EVERY observable side effect in EVERY system** — this is the discipline that catches what confirmation testing misses. For a write, build a **coverage matrix first**: one row per (system × expected side effect) with columns `access available? | evidence captured | gap`. A system you cannot reach is a declared **gap** in the report — never an inferred pass. The success toast is not evidence; a green message with a wrong label behind it is the classic silent failure.
4. Log the result immediately (pass AND fail) in the session log with evidence. Never batch-log from memory.

**Finding rules:**
- Classify: **bug** (violates stated behavior or corrupts data) × **question** (behavior may be intended — ask, don't file) × **improvement** (works, but hurts the user).
- Every finding is a concrete story: who did what, in what order, what happened, what should have happened ("should be: …"). Severity per the fixed definitions in `references/report-template.md`.
- Check candidate bugs against the plan's known-limitations list before filing.
- Environment smells (build changed mid-test, deploy in progress) are findings about the process — flag them and PAUSE rather than report false positives.

**Human gate:** findings and reports are reviewed by the human before leaving the session (no auto-posting to Slack/PRs/issues). AIs post confident nonsense; the human filter is part of the method.

**Output:** session log + findings + the **GO/NO-GO verdict** with the "blocks release?" table (template in `references/report-template.md`). The verdict is the deliverable the team actually wants: fit to ship, or not, and exactly why.

## Output rules (both modes)

- **English always** — plans, logs, findings and reports are written in English regardless of the conversation language (shared-artifact convention).
- **Teach the why** — every generated scenario/charter carries a one-line rationale naming its source: the technique ("Boundary Value Analysis: bugs live at the edges"), the lens, or the real-case pattern ("dual-write divergence: the wrong-label case"). The goal of this skill is to transfer the testing mindset, not only to execute it — a developer who reads the plan should learn *why* each scenario exists.

## Optional integrations (never dependencies)

If these exist in your environment, they compose well — the skill works fully without them:
- An ephemeral-environment skill/tool: spin an isolated env for Execute mode instead of sharing staging (avoids the mid-rollout false findings this skill warns about).
- A screen-recording/walkthrough skill: richer evidence for findings.
- Your team's finish-task/definition-of-done command: invoking this skill from there gives every task a QA pass with no extra step.

## What this skill is NOT

- Not a replacement for the developer's own manual UI/UX pass, nor for an independent QA verification round.
- Not a test-code generator (no Playwright specs as primary output — that can be a by-product).
- Not autonomous release approval: the verdict is a recommendation for the human to confirm.
