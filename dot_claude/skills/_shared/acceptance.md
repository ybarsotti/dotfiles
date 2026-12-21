# Acceptance — agree on "done" before the plan

The user agrees on what is accepted before any plan or code exists. A plan that the user
approves at the end binds the approach. This step binds the outcome, while it is still cheap
to change. `simple-plan`, `deep-plan` and `/quick` run it first, and `jira-workflow` gets it
through them.

## 1. Write `$RUN_DIR/acceptance.md`

Read the ticket, the request and the code that the change touches: the tables, queues, workers
and integrations it will use. Then write one page with these sections, and nothing more:

1. `## Goal` — the outcome in one or two sentences, and the source: the ticket or the user's
   message.
2. `## Requirements` — `R-001` onward. One observable behavior each.
3. `## Business rules` — `BR-001` onward. Each rule names its values: the limit, the role, the
   state, the rounding. Write "none" when the change has no rule.
4. `## Acceptance criteria` — one Given/When/Then for each `R` and `BR` id, with the same id.
   Add `Fails today because:` and what a user sees now. A criterion that already passes
   proves nothing. Say so, or rewrite it.
5. `## Edge cases` — `EC-001` onward: empty, zero, limit, duplicate, retry, permission, wrong
   input. Each one says `Cover now`, `Fail loudly` or `Out of scope`.
6. `## How it will work` — the mechanism in plain words, 3 to 6 short lines, so the user
   and the agent picture the same system. Name each moving part and the path of the data:
   "the import writes rows in one batch, not one insert per row", "a Redis queue feeds a
   worker that sends the email", "the order write and the event go through the outbox, so a
   crash sends nothing twice". Say what runs at request time and what runs later, and what
   happens on a retry or a failure. Add a small flow line such as `request -> table ->
   outbox -> worker -> API` when it helps. No file names and no code.
7. `## Out of scope` — what this change does not do. Never empty.
8. `## Open questions` — only the questions whose answer changes a criterion. Give options
   and your recommendation for each one.

Use the user's words for the domain. Do not invent a rule. When the source is silent, put the
gap in `## Open questions`.

## 2. Get the user's agreement

Show the page, or its link, and wait. The user answers the open questions and corrects the
criteria. Update the page with each answer. Then mark the step:

```bash
workflow.sh done "$RUN_DIR/chain.md" acceptance "user approved: <the user's words>"
```

The command refuses other evidence. Only the user can waive this step, with a message that
names it: `workflow.sh skip <file> acceptance "user waived acceptance: <quote>"`.

## Short form (`/quick` and `/hotfix`)

`/quick` and `/hotfix` write only these parts of the page, with the same ids:

1. `## Goal`, in one sentence.
2. `## Requirements` and `## Business rules` (often "none"): a few ids, one behavior each.
3. `## Acceptance criteria`: one Given/When/Then for each id. For `/hotfix`, one requirement
   for each wrong behavior, and each criterion says `Fails today because:`.
4. `## Edge cases`, each marked `Cover now`, `Fail loudly` or `Out of scope`.

Skip `## How it will work`, `## Out of scope` and `## Open questions`. Section 2 (the
agreement) and section 3 (the ids) still apply.

## 3. Carry the ids forward

- The plan copies each `R`, `BR` and `EC` (`Cover now` or `Fail loudly`) id into its
  `## Evidence map`, with the proof. `workflow.sh done <file> proof` refuses a plan whose
  map leaves out an id of `acceptance.md`.
- The grill, the plan review and `/qa-plan` work from these criteria. A change to a criterion
  after the approval goes back to the user.
- The plan follows `## How it will work`. A plan or a build that changes the mechanism (a
  queue in place of a direct call, a sync job in place of a webhook) goes back to the user
  before the code, with the reason.
