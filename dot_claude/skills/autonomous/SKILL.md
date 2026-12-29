---
name: autonomous
description: Use when the user will be away and wants the run to finish alone, such as "autonomous mode", "modo autonomo", "modo automatico", "vou dormir", "I'm gonna sleep", "don't block yourself", "take the decisions you need", or a `--auto` flag on /implement or /deep-execute. Also use when a /goal message holds such words. The run takes each decision itself, finishes, and reports the decisions.
---

# autonomous

This mode changes how a run asks and stops. It does not change the plan, the tests or the
reviews. It applies to every executor: `/implement`, `/deep-execute`, a repository command
such as `/fb-execute-plan`, and `superpowers:executing-plans`.

## 1. Start

1. Copy the full text of the latest user message to `$RUN_DIR/constraints.md`. Write
   `mode: autonomous` in `$RUN_DIR/decisions.md`. Put both facts in each worker brief.
2. Turn each demand of that message into a row of the step file
   (`~/.claude/skills/_shared/workflow.sh add`). Examples: CI green, one `/ship-it` PR per
   part, `/deep-review` with fixes on each PR, a test in the real app, a demo video.
3. The run ends when each row is `done` with evidence, or `block` with a reason.

## 2. Conflicting instructions

A message can hold a pasted block, such as a command that an agent wrote, and also the words
of the user. When the two conflict, the words of the user win. A later instruction wins over
an earlier one. Record the conflict and your reading as a decision.

Example: a pasted block says "Do not push, open PRs". The user then writes "I want CI green
and PRs with /ship-it". Push the branches and open the PRs. All other limits of the block stay.

## 3. Never stop to ask

| Stop of the normal chain | What to do instead |
| --- | --- |
| A question or a choice | Take the option with the least impact that you can undo. Record it. |
| The engine asks how to finish the branch | Continue with `_shared/after-approval.md`. |
| A round limit with failures left | Try one different approach. Then record it as open and go on. |
| A missing credential, login or external system | Mark the row `block`. Do all other work. |
| A permission dialog or a login in a browser | Do not wait for it. Mark the row `block`. |
| The findings table of the review | Show it in the report. Fix by the normal severity rule. |
| The human review in Lynceus | Present it at the end, in the background. Do not wait. |

Use the computer and browser tools when the user permits them, to test in the real app.

## 4. Actions that stay forbidden

Autonomy is not permission. Without words of the user that name the action, do not:

- merge a PR, deploy, publish, or write to production;
- create real orders or process payments;
- send a message to a person;
- delete data, branches or files that the run did not create;
- force-push a shared branch, or print or move a secret.

## 5. Honest results

Never write `deferred by user` for your own choice. Never record a check that did not run as
`pass`. A blocked row with a clear reason is a correct result.

## 6. Report

Build the report of `_shared/after-approval.md` section 8. Put these sections first:

1. **Decisions taken while you were away**: decision, rejected alternative, reason, and how
   to undo it.
2. **Blocked**: each row, the reason, and the one action that the user takes to unblock it.

Then present the change with the `lynceus:review` skill, in the background. Give it
`decisions.md` and the evidence. Put the Lynceus run folder and the command in the report, so
the user can open the review again. The final chat message gives the report link, the number
of decisions and the blocked rows.
