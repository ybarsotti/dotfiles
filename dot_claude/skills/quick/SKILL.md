---
name: quick
description: Use when invoked via /quick, or when the user asks for the fast path ("modo rápido", "rapidinho", "sem o processo todo") for a small code change with no UI and no business risk. A structured plan with one automatic plan review and one approval gate, TDD, one code reviewer, proof per requirement, PR. Escalates to simple-plan when the change is not eligible.
---

# quick

Build a small change fast. The user chose this path to cut the slow steps of the full flow:
"as vezes é uma alteracao de codigo que nao é complexa e nao tem UI, mas sinto que a IA ta
fazendo todo o processo demorado, entao seria cortar algumas coisas". Running `/quick` is the
user's request to skip the steps below. Quote that line as the skip reason when a skill asks.

`/quick` cuts the user's interactions, not the quality. The user: "a ideia do quick é quebrar
a quantidade de interacao, mas tbm n peder qualidade, revierw continua sendo obrigatorio, plano
certinho tambem etc."

**Dropped:** grill, brainstorm, a second plan-review round, blindspot, shed-light, the plan
page, `/goal`, the `/deep-review` panel, `qa-ui`, `qa-business`, the demo and the run report.

**Kept:** a plan in the task format of `~/.claude/skills/_shared/plan-format.md` that names the
layer and the types of each change, one `plan-reviewer` round, one Plannotator gate where the
user approves the acceptance and the plan together, TDD, one code reviewer, a passing proof for each requirement at HEAD, and the PR through
`/ship-it`. The AI never says the work is done before the `proof` step passes.

## 1. Eligibility

Check the request and the code it touches. Use `/quick` only when every item holds:

- No UI: no screen, component, style or user-visible text changes.
- No business risk: no pricing, billing, order or approval path, no role, permission or
  policy, no migration or table change, no third-party integration or new contract.
- One module, a pattern that the repository already has, about 5 files or fewer.
- The scope has one reasonable reading.

Check the business-risk item with a script, not by judgment. Save the user's request to
`$RUN_DIR/request.md` in section 2, then run it again on the files of the plan and on the diff
after the build:

```bash
risk='billing|pricing|price|invoice|payment|permission|authoriz|role|policy|order|migration|webhook'
{ cat "$RUN_DIR/request.md"; sed -nE 's/^- (Create|Modify|Test): `([^`:]*).*/\2/p' "$RUN_DIR/plan.md"; } | grep -Eio "$risk" | sort -u
```

A word in the output fails the item, unless the match is plainly not that domain (say which
one, and why, in `$RUN_DIR/decisions.md`).

When an item fails, stop. Name the item in one sentence and recommend `/simple-plan` or
`/deep-plan` with `~/.claude/skills/_shared/plan-routing.md`. Wait for the user's answer.
When the scope grows during the build, stop and recommend again.

## 2. Setup and the short plan

```bash
RUN_DIR=~/.claude/quick-runs/$(date +%Y%m%d-%H%M%S)
mkdir -p "$RUN_DIR"
W=~/.claude/skills/_shared/workflow.sh
$W init "$RUN_DIR/chain.md" quick --project "$PWD" --plan "$RUN_DIR/plan.md"
```

Write the user's request, in their words, to `$RUN_DIR/request.md`.

1. **Acceptance.** Write `$RUN_DIR/acceptance.md` with `~/.claude/skills/_shared/acceptance.md`,
   in its short form: a few requirements, the business rules (often "none"), one
   Given/When/Then each, the edge cases.
2. **Context.** Read the rule sources: the nearest `CLAUDE.md` and `AGENTS.md`, `.claude/rules/`,
   and `~/.config/layer-rules/<origin repo name>.json` when it exists. Read one sibling file per
   layer that the change touches: the endpoint, the service, the repository, the schema. Write
   what you found to `$RUN_DIR/context.md`, one line per fact, each with its `file:line`.
3. **Plan.** Write `$RUN_DIR/plan.md` with these parts, in this order:
   1. `## Goal`: the goal of `acceptance.md`.
   2. `## Where the code goes`: a table with one row per change. Columns: file, layer (api,
      service, repository, schema, model, task), what it does, what it reuses (`file:line` of
      the helper, repository or type), and the types it adds. A permission check goes in the
      layer where the project checks it; cite the sibling that does. A query goes in the
      layer that owns persistence. A new type names each field: no `Any`, no bare `dict` or
      `str` for a structured value. A domain concept (an address, a postal code, money)
      gets its own value type that owns its rules, such as equality and normalization. Put its
      row first: the service then uses that type instead of helpers over raw values.
   3. `## Tasks`: each task in the structure of `~/.claude/skills/_shared/plan-format.md`
      section 5 (Files, Interfaces with exact signatures and types, checkbox TDD steps). Run its
      section 7 self-review.
   4. `## Evidence map`: the table of `~/.claude/skills/_shared/spec-evidence.md` section 4.
      Each accepted id gets the test or the command that proves it.
4. **Eligibility again.** Run the risk script of section 1 on the plan's files.
5. **One plan review, no wait.** Start the `plan-reviewer` agent once (`lens: backend`, round 1)
   with the plan, `$RUN_DIR/context.md` and `$RUN_DIR`. Tell it that the quick format applies:
   the plan has only Goal, Where the code goes, Tasks and Evidence map, with no header, Global
   Constraints or Review Focus. Do not fail the plan for those missing parts. Apply each CRITICAL and HIGH finding.
   Record a finding that you do not apply, with the reason, under `## Open findings` in the
   plan. There is no second round. Mark `scope` done with the plan path and the verdict file.
6. **One gate.** Open the acceptance and the plan as one review, in the background:
   `plannotator annotate "$RUN_DIR/acceptance.md" "$RUN_DIR/plan.md" --gate`. This is the only
   point where `/quick` waits. Apply the annotations and gate again until a pass returns none.
   Mark `acceptance` done with `user approved: <their words or the gate output>`.
   In the same message, ask once: human review in Lynceus before the PR, yes or no. Recommend
   yes. Record the answer in `$RUN_DIR/decisions.md`. This is not a second wait.

## 3. Build

1. Use `superpowers:test-driven-development`. Write the failing test, then the code.
2. For a bug, find the root cause with `superpowers:systematic-debugging` first.
3. Run only the focused tests through `~/.local/bin/test-local`, and the type checker on the
   changed files.
4. Commit with a Conventional Commit message. Mark `build` done with the SHA and the test
   result.

Build in this session. Do not start implementer workers for a `/quick` change.

## 4. Review

Start one reviewer on the diff against the base branch:

- **Claude Code:** `Agent(subagent_type="quick-reviewer")`. Give it the base, the plan path
  and the changed files. Do not pass `model`.
- **Codex:** the `quick-reviewer` subagent, or `codex exec -m gpt-6.1-terra --sandbox
  read-only` with this brief: "Read `~/.claude/agents/quick-reviewer.md` and follow it", plus
  the base, the plan path and the changed files.

The `quick-reviewer` agent applies the user's review standards: the checklists of the
`/deep-review` personas and a strict bar on structure and file size. Give it the plan's
`## Where the code goes` table and the layer rules file, when one exists: code in another
layer than the plan says is a blocking finding. Before the review, run the risk script of
section 1 on `git diff --name-only <base>...HEAD`. A new match means the scope grew: stop and
recommend `/simple-plan`. Do not swap in a
generic reviewer.

Fix each finding that is a real bug, a broken requirement or a security issue. Send the fix
back to the same reviewer once. Two rounds at most. Record a finding that you reject, and
the reason, in `$RUN_DIR/decisions.md`. Mark `review` done with
`"<HEAD short sha>: <n> blocking found, <n> fixed, 0 open"`.

## 5. Proof

Run each proof of the Evidence map at HEAD. Write `$RUN_DIR/evidence.tsv` as
`~/.claude/skills/ship-it/references/proofs.md` says. Then run
`$W done "$RUN_DIR/chain.md" proof "$RUN_DIR/evidence.tsv"`. The command refuses while a
requirement has no passing proof at HEAD. Fix the gap. Do not tell the user that the work is
done before this step passes.

## 6. PR

When the user chose Lynceus, present HEAD with the `lynceus:review` skill and act on the
feedback. Otherwise write `Lynceus skipped: "<their words>"` in `decisions.md`. In delegate mode
write `Lynceus deferred: delegate mode` instead (`_shared/delegate.md`). `/ship-it` needs one of
these lines.

Run `/ship-it` with `--plan "$RUN_DIR/plan.md"`. Its chain gate accepts the `/quick` review
and the `proof` step in place of `/deep-review` and QA. Mark `pr` done with the PR URL. Report
to the user in 5 lines or fewer: the PR, the requirements and their proofs, and the open
risks.
