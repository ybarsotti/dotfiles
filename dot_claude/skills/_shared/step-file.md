# The step file of a planning run

A planning skill (`deep-plan`, `simple-plan`) creates a step file with
`~/.claude/skills/_shared/workflow.sh init "$RUN_DIR/chain.md" <skill> --project "$PWD"`.
The file lists every phase of the skill and every step of the build chain.

- Mark each step when it ends, as section 0 of `after-approval.md` says: `done` with its
  evidence, `skip` with the reason, `wait` or `block` before you end a turn.
- After each phase, run `workflow.sh status`. Tell the user what is done, what is next and what is left.
- Write the step file path in the `**Step file:**` line of the plan header.
- The Stop hook `workflow-gate.sh` blocks the end of a turn while a step is open.
- When the user says not to build ("only plan", "do not implement", "não implementa"), run
  `workflow.sh close "$RUN_DIR/chain.md" "plan only"` after the approval. "Stop at the plan for
  my approval" is not that: it asks for the gate, and the build starts when the gate approves.
- A new change request in the same session, after `close` or after the PR, is a new run of the
  skill. Run `workflow.sh reopen <file> "<the close reason>"`, or start a new run folder, and
  begin at the first open step. Write the plan inside the skill, so the plan review and the gate
  run for each change. The hook `plan-path-guard.sh` refuses a plan file in
  `docs/superpowers/plans/` when the step file of the session is closed.
