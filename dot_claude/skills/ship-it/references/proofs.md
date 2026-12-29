# Proofs (Phase 0.5)

2. **Write the agent rows.** Take the plan's `## Evidence map`. Without one, add the map to
   the plan first: one row per requirement, rule and `Cover now`/`Fail loudly` edge case, with
   the test or command that proves it. Write a `test` or `command` proof as a command that runs
   from the repository root. Then write one line per `qa` and `review` row to
   `$RUN_DIR/evidence.tsv`: id, claim, proof, result (`pass`, `fail`, `not run: <reason>`),
   and the short SHA of HEAD. The proof of a `qa` or `review` row is a report
   file, as a path relative to `$RUN_DIR` (copy the `--evidence` artifact there). The report
   holds the id and
   `PASS` or `GO` on one line, and the HEAD SHA. A URL is not a proof. In a `test` or `command`
   proof, chain commands with `&&` only. A row that the
   user deferred has the result `deferred by user: "<their words>"`.
3. **The script runs the proofs.** Run `~/.claude/skills/_shared/evidence-check.sh <plan>
   "$RUN_DIR/evidence.tsv"`. It runs each `test` and `command` proof at HEAD, through
   `test-local` for a test runner, and writes the result and the SHA into `evidence.tsv`. The
   output of each run is in `$RUN_DIR/proofs/<id>.log`. A failed or missing proof blocks the
   PR: fix each gap that it lists and run it again. Build the `## Evidence by requirement`
   table from `evidence.tsv` after the check passes. Never write `pass` for a proof that did
   not run.
   One exception: a `qa` row with `not run: <url> did not answer` passes with `--draft`. Open the
   PR as a draft and list the ids of the `NOT RUN` line in its body.
4. **Deviations.** Copy the plan's `## Deviations` rows, or `None`.
