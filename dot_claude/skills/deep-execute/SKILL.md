---
name: deep-execute
description: Use when invoked via /deep-execute, or when an approved deep-plan plan has a parallel execution shape with disjoint lanes and the user wants parallel agents to build it. Does not write plans (deep-plan) or run serial plans (implement).
---

# deep-execute

You are the **orchestrator** of a `/deep-execute` run. An approved plan declares lanes with
disjoint `owns` globs, an agent per lane, and one API contract. Every deterministic check —
plan validation, boundary enforcement, contract validation, round gating — is a script call.
Your job is the judgement around those calls: which lane to wake, whether a `blocked` event
is real contract drift or a question you can answer, whether a failing round is worth a retry
or a human.

**You never write lane code.** Lane workers do that, in parallel, each in its own Orca
terminal, inside the SAME shared worktree. You commit, you gate, you reply.

Scripts live in `~/.claude/skills/deep-execute/scripts/`. `RUN_DIR` defaults to
`~/.claude/deep-execute-runs/run-YYYYmmdd-HHMMSS`.

**Autonomous mode.** On `--auto`, or words such as "I'm gonna sleep" or "don't block yourself",
follow the `autonomous` skill for the whole run, and put it in each lane brief.

## Phase 0 — Preflight

1. Open `/goal` unless a goal is already active, with the finished run as the objective:
   every lane done and gated, reviewed, QA green, PR open, report built. If `/goal` is
   unavailable, say so in one line and continue under the *Continuous run* rule.
2. Require a clean worktree (`git status --porcelain`). Uncommitted work at init time
   predates `baseline_commit` and reads as an unowned write from no lane.
3. Do not ask the user for agents. Each lane runs the agent of the plan, which
   `validate-plan.sh` already checked against `agents.allowlist`. A user override arrives as
   `--agent LANE=AGENT` and must be one line of that file.
4. On `--dry-run`, run `init-run.sh ... --dry-run`, show its output, and stop.

## Phase 1 — Contract and shared files, then scaffold and launch

1. Materialize the contract file and every `shared_read_only` path and commit them. They are
   committed before fanout and are read-only afterwards; `init-run.sh` refuses to start
   otherwise.
2. `init-run.sh PLAN RUN_DIR CWD ORCH_SURFACE [--max-rounds N] [--agent LANE=AGENT]...`
   validates the plan, records `baseline_commit`, and writes `manifest.json` (round 1,
   max 3 rounds by default), `events.jsonl`, `lanes/<lane>/replies/` and the `launch/`
   directory: one rendered brief per lane (tasks, owns, test command, contract, script
   paths), the worker rules, and the agent and session id of each lane. It refuses a
   `RUN_DIR` that already holds a run.
3. `orca-launch.sh RUN_DIR LANE...` opens one Orca terminal per named lane in the run's
   workspace (`orca worktree current`) and runs `worker-loop.sh` in it. Launch only the lanes
   with an empty `depends_on`. Launch each other lane when every lane in its `depends_on`
   emitted `done`. A lane that starts before its inputs exist only reports `blocked`. Outside Orca, start
   `worker-loop.sh RUN_DIR LANE` in any terminal, or with `nohup` (README, *Without Orca*).

## Phase 2 — Monitor and react

Hold a `Monitor` on `monitor-events.sh RUN_DIR`, in a loop. Branch on the JSON `.type`, never
the exit code: `timeout` and `monitor_error` exit 1, everything else exits 0. The filter covers
the happy path and the failure path alike: `waiting`, `blocked`, `question`, `done` — and
`invalid_event`, `vanished_pane`, `fatal_signature`, `monitor_error`, `timeout`. A filter that
knows only the first four goes silent on a crash, and silence reads as "still working".

The `Monitor` catches the events that a lane emits.

**Wait for events; never poll.** Between two events, end the turn. Do not read lane terminals,
run `board.sh`, run tests or post "still building" status on a timer: each check rereads the
whole context of this session. Report to the user only when a lane finishes, fails or asks.

**Acknowledge each event trigger after you acted on it:** `monitor-events.sh RUN_DIR --ack
<seq>`. Until then every call returns the same trigger, so nothing is lost when you crash
between the trigger and the reply.

- **`question`** — answer from the plan or the contract when they decide it. Otherwise take
  the decision with the least impact, send it to the lane with `reply.sh RUN_DIR LANE
  "<answer>"`, and post it for review (`_shared/inbox.md`, "Decisions during a build chain").
  Ack it. No lane waits for the user.
- **`waiting`** — read `board.sh RUN_DIR` and wake the lane only when every lane in its
  `depends_on` has emitted `done`. An unsent wake strands the lane: it is an incident.
- **`blocked` — contract drift.** A worker blocked on the contract means the contract is
  wrong. A contract change is a decision, never a stop: take the decision with the least impact, record
  it, and send it to the Inbox (`_shared/after-approval.md` stop cases, `_shared/delegate.md`
  in delegate mode). Then: tell the affected lanes to pause, edit the contract,
  bump its semantic version, commit it, run `contract-bump.sh RUN_DIR <version>`, then `reply.sh RUN_DIR --all
  "<new version + summary>"`. The bump records the approved checkpoint that the gate compares
  the contract against.
- **`done`** — commit the files of that lane at once, so an hour of lane work is never only
  in the worktree. Stage only its `owns` globs, because other lanes still write:
  `git add -- ':(glob)<owns glob>'...` and `git commit -m "<type>(<lane>): <tasks of the round>"`.
  Never `git add -A` while a lane runs. Then launch each lane whose `depends_on` lanes are now
  all `done` (Phase 1 step 3). Once every lane emitted `done` in this round, gate
  the round.
- **`invalid_event` / `fatal_signature` / `monitor_error`** — investigate the lane
  (`board.sh --lane LANE`, `lanes/<lane>/worker.log`) before you restart or escalate.
- **`vanished_pane`** — the worker loop died. Relaunch it with `orca-launch.sh RUN_DIR LANE`;
  it resumes the same session and delivers the replies that waited on disk.
- **`timeout`** — call `monitor-events.sh` again unless the silence looks like a stall.

`decision` events never interrupt a round. When a lane makes a real design choice, tell it to
record it with `decision.sh`, and add the `D-NNN` row to the plan's `## Deviations` yourself
(`_shared/spec-evidence.md` §3) — the run-state check accepts deviation-only plan edits.
Record your own decisions in `RUN_DIR/decisions.md`.

## Phase 3 — Round gate and round review

Once every lane emitted `done` for the round, run `round-gate.sh RUN_DIR ROUND --json`. It
checks, cheapest first: round bound and retry budget → round complete → lane tests →
acceptance commands → contract (`validate-contract.sh`) → run state (`validate-run-state.sh`).

**A failing `round-gate.sh` JSON is a hard gate: read the failed item, route the fix to the
owning lane with `reply.sh`, rerun the gate — never advance the round on a failing gate.**
`warn` items never block, but read each attribution warning before you commit. After 3 failed
gates of one round, the gate refuses the round: report what is still open and ask through the
Inbox (`_shared/after-approval.md`, stop cases).

Run the gate only, not the full suites. The lane test commands are focused, and CI runs the
full suites on the PR (`~/.claude/CLAUDE.md`, "Test Runs — CI First"). When the round passes,
commit what is left (`git add -A && git commit`). Do not run `/deep-review` on
the round: the panel reviews the whole run once, in Phase 4.
Round 1 gets orchestrator review before anything reaches the human. Then bump
`manifest.json`'s `round` and start the next round, or mark the build done
(`workflow.sh done <step file> build "<round gate JSON path>, <commit>"`) and go to Phase 4.

**After `max_rounds` rounds, report what is still open and ask through the Inbox
(`_shared/after-approval.md`, stop cases; `_shared/delegate.md` in delegate mode).** `round-gate.sh` refuses a round above
the cap on its own.

## Phase 4 — The shared chain, through the lanes

Run steps 2 to 8 of `~/.claude/skills/_shared/after-approval.md` in order, unattended, with
its `/deep-execute` routing: every `/deep-review` runs `--no-fix --no-simplify`, and every fix
from review or QA goes to the owning lane with `reply.sh`, then `round-gate.sh`, then a
commit. A file that no lane owns goes to a fresh implementer worker
(`~/.claude/skills/_shared/orca-workers.md`). Mark the phases with
`set-phase.sh RUN_DIR review|qa|delivery` as you reach steps 2, 3 and 7. Record each landed and
rejected finding with `decision.sh` while it is still true. Mark each chain step in the step
file that the plan header names (`**Step file:**`) with `~/.claude/skills/_shared/workflow.sh`
at the moment it ends, in the same turn: `review` after the last review round, `qa-ui` and
`qa-business` with their verdicts, `fix` after the last fix round. Use `workflow.sh wait` with
the round number while a step loops. `/ship-it` reads this file, so a stale row blocks the PR.
The final review over the whole change always runs (`/deep-review`, or the code review stage
of the repository workflow); its step cannot be skipped.
After the last fix round converges and before the freeze, run `Skill(skill="simplify")` once over
the changed files, in this session. The lanes are idle by then, so one pass does not fight a
lane. Gate it with `round-gate.sh`, then commit. This completes the full `/deep-review` process
that the report-only rounds skipped.

Before step 7, freeze: commit, record the full `git rev-parse HEAD`, and run `plan-stamp.sh
check PLAN`. Never finish on a changed plan or on stale QA evidence. Build the report of
Phase 5 first. Then open the PR with `/ship-it` and its watch.

## Phase 5 — Run report (step 8 of the chain)

Write `RUN_DIR/how.md` first, with the read-only agent and the brief of
`_shared/after-approval.md` section 8. The script puts it in the report as "How it works".

```bash
build-run-report.sh RUN_DIR --final-sha <full-sha> \
  --review ~/.claude/deep-review-runs/<RUN_ID>/report.md --qa <qa-index.html>
```

It writes `RUN_DIR/report/index.html` from the run directory alone: what was built, the
lanes, every recorded decision, `decisions.md`, the `D-NNN` deviations, drift, the board and
timeline, review, QA, open findings and the PR. Omit `--review` or `--qa` only when that
artifact does not exist; the page says so. The PR does not exist yet: `/ship-it` links the report. **Do not hand-write or supplement this page from
memory.** A decision no one recorded is absent from it, and that absence is the truthful
output. Close with `finish-run.sh RUN_DIR [--qa PATH]`, which refuses a missing or unrendered
report. Send the report summary to the run's Inbox thread with `report/index.html` in
`attachments` (`_shared/inbox.md`). Then open the PR with `/ship-it` and its watch, and leave the
lane loops alive: the PR watch can send review fixes to them. `/pr-approved` closes the lane
tabs after the merge. When the user drops the run, stop each lane (`lanes/<lane>/stop`) and
close its tab (`orca terminal close --terminal <block_ref> --tab --json`).

## Resume (`--resume RUN_DIR`)

Reconstructible from disk: `manifest.json` (round, `max_rounds`, contract, checkpoint), the
launch manifest (agents, session ids), the event history via `board.sh`, every unacknowledged
trigger, and every round committed to git. **Not** reconstructible: whether a lane's process
is still alive and mid-edit — the last event proves only what the lane last reported.

1. Never run `init-run.sh` again; it refuses an existing run.
2. Run `run-status.sh RUN_DIR`. Relaunch each `dead` lane with `orca-launch.sh RUN_DIR LANE`.
3. Restart the `Monitor`. Its first liveness probe runs at once, and it replays every
   unacknowledged `question`, `waiting` and `blocked` event before anything new.

## Attribution is self-declared, not authenticated

`worker-<lane>.files.txt` is a log a lane writes about itself; any process with access to
`RUN_DIR` could log any path under any lane's name. Never describe it as proof of who wrote
what. The one enforced boundary is `changed-files-within-union` in `validate-run-state.sh`:
computed from git only, independent of any worker's claims. `changed-files-attributed-once`,
`worker-file-logs-valid` and `post-done-writes-absent` are advisory `warn` signals. Decision
records are the same: a lane's own account of its reasoning, not an audit trail.

## Rules

- **You orchestrate; you never implement.** The only way this session writes feature code is
  an explicit user request (deep-plan's option B), and a plan that reached `/deep-execute` did
  not make one.
- **Continuous run.** Phases 2 to 5 run end to end without a check-in. Stop only for a
  blocker no agent can decide: an ambiguous product decision, a contract change, a missing
  credential, a spent retry budget, the round or QA cap.
- Workers never run `git` (claude lanes have it as a disallowed tool);
  the orchestrator is the sole committer, between rounds.
- The plan's validated agent runs; `--agent` overrides it with a line of `agents.allowlist`.
- **Documentation is part of done.** The plan's `## Documentation impact` edits belong to a
  lane like any other file.
- **Use the code-intel tools, not `grep`.** Lanes run without MCP servers, so tell every lane
  to use the `gitnexus` CLI (`context`, `impact`, `detect-changes`) and Graphify. You keep Serena
  and the GitNexus MCP. Refresh the indexes after the run.
- The run report is built from the run directory by `build-run-report.sh`, never written by
  hand.
