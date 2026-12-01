---
name: quick
description: Use when invoked via /quick, or when the user asks for the fast path ("modo rápido", "rapidinho", "sem o processo todo") for a small code change with no UI and no business risk. Short plan, TDD, one reviewer, proof per requirement, PR. Escalates to simple-plan when the change is not eligible.
---

# quick

Build a small change fast. The user chose this path to cut the slow steps of the full flow:
"as vezes é uma alteracao de codigo que nao é complexa e nao tem UI, mas sinto que a IA ta
fazendo todo o processo demorado, entao seria cortar algumas coisas". Running `/quick` is the
user's request to skip the steps below. Quote that line as the skip reason when a skill asks.

**Dropped:** grill, brainstorm, plan-reviewer rounds, blindspot, shed-light, the Plannotator
gate, `/goal`, the `/deep-review` panel, `qa-ui`, `qa-business`, the demo and the run report.

**Kept:** acceptance agreed with the user before the build, TDD, one reviewer, a passing proof for each requirement at HEAD, and the PR through
`/ship-it`. The AI never says the work is done before the `proof` step passes.

## 1. Eligibility

Check the request and the code it touches. Use `/quick` only when every item holds:

- No UI: no screen, component, style or user-visible text changes.
- No business risk: no pricing, billing, order or approval path, no role, permission or
  policy, no migration or table change, no third-party integration or new contract.
- One module, a pattern that the repository already has, about 5 files or fewer.
- The scope has one reasonable reading.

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

First agree on acceptance with `~/.claude/skills/_shared/acceptance.md`, in its short form: a
few requirements, the business rules (often "none"), one Given/When/Then each, the edge
cases, and `## How it will work` in 2 or 3 lines. Show `$RUN_DIR/acceptance.md` and wait for the user's answer. This is the only point
where `/quick` waits. Mark `acceptance` done with `user approved: <their words>`.

Then write `$RUN_DIR/plan.md` with two parts, and nothing more:

1. `## Goal`: the goal of `acceptance.md`.
2. `## Evidence map`: the table of `~/.claude/skills/_shared/spec-evidence.md` section 4. Each
   accepted id gets the test or the command that proves it.

`/quick` has no plan gate. Mark `scope` done with the plan path.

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
`/deep-review` personas and a strict bar on structure and file size. Do not swap in a
generic reviewer.

Fix each finding that is a real bug, a broken requirement or a security issue. Send the fix
back to the same reviewer once. Two rounds at most. Record a finding that you reject, and
the reason, in `$RUN_DIR/decisions.md`. Mark `review` done with
`"<HEAD short sha>: <n> blocking found, <n> fixed, 0 open"`.

## 5. Proof

Run each proof of the Evidence map at HEAD. Write `$RUN_DIR/evidence.tsv` as
`~/.claude/skills/pr-description/references/proofs.md` says. Then run
`$W done "$RUN_DIR/chain.md" proof "$RUN_DIR/evidence.tsv"`. The command refuses while a
requirement has no passing proof at HEAD. Fix the gap. Do not tell the user that the work is
done before this step passes.

## 6. PR

Run `/ship-it` with `--plan "$RUN_DIR/plan.md"`. Its chain gate accepts the `/quick` review
and the `proof` step in place of `/deep-review` and QA. Mark `pr` done with the PR URL. Report
to the user in 5 lines or fewer: the PR, the requirements and their proofs, and the open
risks.
