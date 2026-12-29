# After plan approval — the build chain

The approval of the plan is the go signal. Do not stop at a handoff and do not wait for the
user to type the next command. Run the steps below in order, unattended, until the PR is open
and the report is delivered. `deep-plan`, `simple-plan`, `jira-workflow`, `implement` and
`deep-execute` all use this chain. This file is the only full description of it; other files point here.

**Autonomous mode.** When the user will be away, or says not to block (`--auto`, "I'm gonna sleep",
"don't block yourself", in any language), follow the `autonomous` skill. It replaces each question and each stop
of this file.

Stop early only in these cases:

- The user said not to build, for example "only plan", "plan only", "do not implement",
  "não implementa" or "só o plano".

A request to approve the plan is not a stop. "Stop at the plan for my approval", "wait for my
approval" and "I want to review the plan first" ask for the Plannotator gate, which every plan
has. When the gate approves, the chain starts. When you cannot tell whether the user wants the
build, ask one question at the approval: build now, or stop at the plan. Never close the run
on a guess.
- A decision is never a stop. The orchestrator takes the decision with the least impact,
  records it, sends it to the Inbox for review, and goes on (`_shared/inbox.md`, "Decisions
  during a build chain").
- A loop below reaches its round limit with failures left. Report them and ask.

In delegate mode (`_shared/delegate.md`) none of these asks the user. That file says what
happens at each one.

The ultracode question of option C is not a stop case. The planning skill asks it once, at
plan approval, before this chain starts (`plan-routing.md`). This chain never asks it.

## Waiting

Never wait in a foreground loop (`until`/`while` with `sleep`, a repeated `orca orchestration
check`, `gh run watch`). The `poll-guard.sh` hook refuses it. Orca wakes this session when a
worker reports. A background command wakes it when it exits. For CI and other external state,
use the `Monitor` tool, or `run_in_background: true`.

## 0. Hold the chain open

1. Open `/goal` unless a goal is already active. State the objective as the finished result:
   "built, reviewed, QA green, PR open, report delivered". Name the plan path in it.
   `/goal` is a command that only the user can type. When this session cannot open it, print
   the exact `/goal <objective>` line for the user in one line and continue. Do not stop for
   it: the step file of item 3 and the Stop hook hold the chain open.
2. Record each decision you make on the way in `$RUN_DIR/decisions.md`: the decision, the
   rejected alternative, and the reason. The report reads this file.
3. Keep the step file `$RUN_DIR/chain.md` with `~/.claude/skills/_shared/workflow.sh`. The
   planning skill creates it at its start, with the planning steps and the chain steps of
   `_shared/workflows/chain.steps`. When `/implement` starts without a planning run, create it:
   `workflow.sh init "$RUN_DIR/chain.md" implement --plan <plan>`.
4. Add one build row per task of the plan, in order:
   `workflow.sh add "$RUN_DIR/chain.md" build.<n> "<task>" --after build`.
5. Mark each step in the same turn that it ends, with its evidence. A row that still says
   `waiting` after its step ended blocks `/ship-it`:
   - `workflow.sh done <file> <id> "<path, URL, or command and result>"`;
   - `workflow.sh skip <file> <id> "<reason>"` when the step does not apply. To skip a planning
     or review step (grill, plan review, a review round, blindspot, Plannotator, `/deep-review`,
     QA), the reason must quote the user's message in this run that names the step. Without
     that quote, run the step;
   - `workflow.sh wait <file> <id> "<worker>"` before you end a turn to wait for a worker;
   - `workflow.sh block <file> <id> "<question>"` before you ask the user.
6. At the end of each task and each step, run `workflow.sh status <file>`. Tell the user in one
   short block what is done, what is next, and what is left.

**An instruction of the user is a step.** When the user says "before X, do Y" (validate with
Codex, show me first, run it against staging), add Y as a row before X at once:
`workflow.sh add <file> <id> "<Y, in the user's words>" --after <the step before X>`. Do not
start X while that row is open. Its evidence is what Y produces, not proof that a tool ran.

**Evidence is the output of the check.** A step is done when its evidence shows the check
itself: the test output, the diff, the report, the images. "The tool could read the files" is
not the evidence of a review. A step whose id starts with `visual` or `qa-ui` needs images:
`workflow.sh done` refuses it without an existing image file or a folder that holds images.

The Stop hook `~/.claude/hooks/workflow-gate.sh` blocks the end of a turn while a step is
`todo`. The `review` step cannot be skipped after code was built. The `proof` step also cannot
be skipped after code was built. Only the user's message can waive it: give the reason as
`user waived proof: <quote>`, in `skip` or in `close`. When the user stops the run, run
`workflow.sh close <file> "<reason>"`. When the user then asks for the build, run
`workflow.sh reopen <file> "<reason>"` and start the chain at its first open step.

## Parallel agents run in Orca

Start each agent that runs beside this session as an Orca worker: the QA agents, the
`ui-designer`, a Codex implementer. An Orca worker is a full interactive session, so it has the
`Artifact` tool that `claude -p` lacks. Load the guide once with `orca skills get
orchestration`, then start the worker:

```bash
WT="id:$(orca worktree current --json | jq -r '.result.worktree.id')"
orca orchestration worker-start --worktree "$WT" --agent claude --model sonnet --json \
  --spec "Read ~/.claude/agents/qa-ui.md and follow it. <the inputs it lists>"
```

QA and UI analysis run on a mid-tier model, never on the top tier. Start the `qa-ui` and
`qa-business` workers with `--model sonnet`. A Codex QA worker uses `gpt-6.1-terra`, never
Opus, Sol or Astra. The build and the plan keep their own models.

- Start every independent worker, then end your turn. Orca wakes you with each `worker_done`.
- Add `--keep-open` when the user will talk to the worker, as with the `ui-designer`.
- A worker that must run without permission prompts starts in its own terminal:
  `orca terminal create --worktree "$WT" --command "claude --dangerously-skip-permissions" --json`,
  then `orca orchestration worker-start --task <task_id> --terminal <handle>`.
- Close the tab of each worker when its work is settled. Orca closes the tab of a worker that
  `worker-start` opened about 2 minutes after `worker_done`. It never closes a terminal that
  you created first, nor a `--keep-open` worker. Close those yourself with
  `orca terminal close --terminal <handle> --tab --json`: after `worker_done`, after a
  failure, and when the user is done with a `--keep-open` worker. A finished run leaves no
  worker tab open (`_shared/orca-workers.md` step 8).
- Outside an Orca workspace (`orca worktree current` fails), use the `Agent` tool with the same
  agent name. Never use `claude -p` for an agent that needs the `Artifact` tool.

**The repository's own workflow comes first.** When the repository defines one, it owns each
stage it covers, and this chain runs only the steps it lacks (`_shared/repo-workflow.md`).

## Keep up with the base

The base branch moves while the chain runs. Before section 2, before section 4 or 5, and
before `/ship-it`:

1. Run `git fetch` and compare the base with the merge base of the branch.
2. When the base moved, rebase onto it.
3. When the new base commits touch the files of this change, run the focused tests of those
   files at once, and tell the user in one line which PR changed them.

A conflict found here costs minutes. The same conflict found after QA costs a QA run.

## 1. Build

**Record the start.** Before the first task, write the UTC time
(`date -u +%Y-%m-%dT%H:%M:%SZ`) in the plan's `**Build started:**` line and in
`$RUN_DIR/timing.md` as `build_started: <time>`. That file also holds `plan_started: <time>`,
from the plan header. The report shows both times and the time to the PR.

**Start the environment now, in parallel with the build.** When the plan has QA steps or a
canvas, start one environment worker before the first task (an Orca worker under Orca, else a
background agent). It brings up the app, runs items 1 and 2 of the step 3 preflight, writes
`$RUN_DIR/qa/env.md` with the URL and the blockers, and stays open. It adds every process it
starts to `$RUN_DIR/qa/pids`, one PID per line. Do not wait for it: the build goes on. Step 3
only reloads the app at HEAD.


The executor comes from the last section of `~/.claude/skills/_shared/plan-routing.md`:
A is `/deep-execute`, B is the `implement` skill, C is `Workflow`, D is Codex. The planning
skill picks it before this chain starts. Run option C only when `$RUN_DIR/decisions.md`
records the user's ultracode opt-in, or the session runs at ultracode effort. Without either,
run option B.

The session that planned orchestrates. It does not write feature code. Build with strict
TDD. Record each departure from the plan as a `D-NNN` row under the plan's `## Deviations`.

**Review the whole change once, in step 2.** Do not run `/deep-review` after each part (a task
in option B, a round in option A, a stage, or a slice in option D). Each part passes its own
tests and gates before the next part starts. In option C, the workflow's adversarial reviewer
still runs as `plan-routing.md` describes ("How option C runs").

`/deep-execute` runs steps 2 to 8 itself. For options B, C and D, run them from this session.
Under every option, the final review of step 2 runs over the whole change: `/deep-review`, or
the code review stage of the repository workflow. No executor skips it.

**Under `/deep-execute`, the lane that owns the code applies every fix.** Run the
`/deep-review` with `--no-fix --no-simplify`, so the review only reports. Send each fix to
the owning lane with `reply.sh RUN_DIR LANE "<finding, file, line, fix>"`, gate the fix with
`round-gate.sh`, then commit. A file that no lane owns goes to a fresh implementer worker
(`orca-workers.md`).

## 2. Review

1. When the repository workflow has a code review stage, run it and skip this step
   (`_shared/repo-workflow.md`). Add two inputs to its brief: the rows of
   `python3 -I ~/.claude/skills/deep-review/scripts/dup-signals.py . <base>` and of
   `call-signals.py` from the same folder, and the
   paragraphs "The plan has it is not a pass" and "A copied pattern is judged" of
   `deep-review/personas/simplicity.md`. A repository review that asks only "is it in the plan?" misses
   duplicates and weak copied patterns. Otherwise run `/deep-review` over the whole change (the review variant rule: the chain uses the skill default, `auto`. `auto` picks the full panel for the first review of a large or risky diff and one reviewer for a small diff. Name `default` only to force the panel. Other files point here), with its full process: every phase, the
   fix rounds and the simplify pass. Each part had its own review; this pass checks how the
   parts fit together. Its Phase 4.5 fixes every CRITICAL and HIGH finding and
   re-runs the panel on the fix delta only (`--scope <round base> --prior <run>`), for 3 fix
   rounds at most.
2. A separate agent applies the fixes. The reviewer never fixes its own finding. Start the
   `fixer` agent as `orca-workers.md` describes. Under `/deep-execute`, that agent is the owning lane
   (section 1).
3. Do not fix MEDIUM or LOW findings (P2 and P3). Record each one, with the reason, under
   `## Open findings` as a follow-up.
4. A diff of more than 40 changed files gets two passes: one review per area (backend,
   frontend, or each app), and one cross-cutting pass of the `simplicity` and `architecture`
   personas over the whole diff, for duplicates, layers and thin wrappers. One pass over 125
   files spreads the attention too thin.

**Show every finding to the user.** Before a fix list goes to a fixer, show the user one table
with every finding of every reviewer, nits included: id, severity, one-line problem, your
recommendation (fix or skip) and the reason. Never drop a finding from the table because of
its severity. The user decides what a skip covers. A finding left out of the table is a lost
finding.


## 3. Is the environment ready?

Find the app URL in this order: the `base_url` of `qa-plan.yaml`, the QA steps of the plan,
the project `CLAUDE.md`. Check it with `curl -sf -o /dev/null <url>`.

- It answers: run the preflight below, then steps 4 and 5.
- It does not answer: read `$RUN_DIR/qa/env.md` and fix its blockers once. When it still does
  not answer, do not skip step 5 on your own. Only the user's message can waive QA. Record the
  step as blocked (`workflow.sh block`), then fix or start the environment, or ask the user. In delegate mode, ask through
  the Inbox (`_shared/delegate.md`). When a canvas exists, you can run step 4 meanwhile:
  `qa-ui` then compares from the recordings, the screenshots and the code.

**Preflight, once, before any QA agent starts.** An environment defect found inside a QA run
costs a full restart. Check in one pass, with one script in `$RUN_DIR/qa/preflight.sh`:

1. Sign in with each persona of the QA plan. Record which ones fail.
2. Check each feature flag, secret and setting that the plan needs, on the frontend and the
   backend. Check that the deployed SHA is HEAD.
3. Build the shared test data once: the accounts, catalogs and contracts that several
   scenarios use. Write their ids to `$RUN_DIR/qa/fixtures.json`. A scenario builds only the
   data that is its own.
4. When a scenario compares with `main`, run that baseline on `main` now, not after the
   branch runs.

List every blocker in one message. Fix the blockers you can fix. Ask the user once for the
rest, with the options. Start QA only when the preflight passes.

## 4. UI parity — the `qa-ui` agent

**Check the first screen early, not only at the end.** When the plan has a UI design pass or a
canvas, the build checks each screen as soon as it renders:

1. After the first task that renders a new or changed screen, add a row
   `workflow.sh add <file> visual.<screen> "qa-ui on <screen>" --after build.<n>`.
2. Run the `qa-ui` agent on that screen only, against its design images.
3. Fix the differences with the `fixer` before the next task that touches a screen starts.
4. Mark the row done with the folder of the `qa-ui` screenshots. Repeat for each new screen.

The step below is the final pass over every screen.

Run this step when the plan has a UI design pass, or when a canvas exists for the change.
The visual pass of the agent that built the UI does not replace this step. `/ship-it` refuses to
open the PR without a `MATCH` from this agent for the head commit (its Phase 0.6 chain gate). Dispatch the `qa-ui` agent with:

- the plan path, and the `Canvas:` URL of the UI design pass when the plan has one;
- the app URL and the routes of the changed screens;
- the output folder `$RUN_DIR/qa/ui/`.

Run it as an Orca worker. It reads the canvas with the `Artifact` tool. The agent screenshots each new or changed element at desktop width and at 390 px. When a
canvas exists, it compares each element with its artboard. The implementation must match the
artboard: layout, spacing, copy, color, type, states and icons. The agent returns one row per
difference.

### Copy review — the `ux-writer` agent

After the final `qa-ui` pass, start the `ux-writer` agent in `review` mode with the `copy.tsv` of `qa-ui`,
one line about who reads the screens, the project's `docs/voice.md` when it exists, and the output folder `$RUN_DIR/qa/copy/`. Give it
nothing else: it judges the words without the code or the plan. Send each `cut` and `rewrite`
row to the `fixer`. A `cut` or `rewrite` row blocks the PR until it is fixed or the user waives
it in writing. Run it with the `Agent` tool, also in Orca: it reads one file and needs no
pane. Record it with `workflow.sh add <file> copy "copy review"`, then
`workflow.sh done <file> copy "<path of copy.md>"`.

### Open `qa-ui` rows

A `qa-ui` row of any severity, LOW included, blocks the merge until the `fixer` fixes it or
the user waives it in writing. A round cap does not waive a row. When an implementer reports
`BLOCKED: no stack`, start the app and run `qa-ui` on that task before the next task starts.

## 5. Business rules and end to end — the `qa-business` agent

Dispatch the `qa-business` agent with the plan path, `qa-plan.yaml` when it exists, the app
URL, and the output folder `$RUN_DIR/qa/business/`. It runs each requirement and each
`Cover now` edge case through the real UI. It checks every side effect: the database row, the
API response, the email, the queue. It records a video of each flow.

Run steps 4 and 5 in parallel. They touch different things.

**Split the run by scenario.** One agent with a long list stops early and leaves most
scenarios unrun. Give each agent one scenario, or a few that share data, with the plan,
`fixtures.json` and its output file `$RUN_DIR/qa/business/scen/<id>.json`. Run up to 4 agents
at a time from the start. A scenario is done only when its file exists. An agent that meets a
blocker writes `BLOCKED` with the reason in its file and stops. The other agents continue.
Merge the files into one report at the end.

**Time budget.** Give the user the expected QA time before it starts. Tell the user at once,
with what is done, the blockers and the options, when one of these is true:

- 45 minutes pass and no scenario file exists;
- a QA run ends with no scenario done;
- the run takes twice the expected time.

Do not start a third QA run without the user's answer.

When the task fixes an urgent defect (`plan-routing.md`, "A defect in production"), the
budget is 30 minutes. Past it, stop the local
QA. Push the branch and open the PR as a draft, so CI runs the suites while QA continues on
the scenarios that are left.

## 6. Fix and re-test

1. The `fixer` agent fixes every difference from step 4 and every failure from step 5.
   Start it as `orca-workers.md` describes. The QA agents never fix code.
2. Re-run only the QA agent that found the problem, on the fixed commit.
3. Stop after 3 rounds. Report what is still open and ask the user. The chain runs unattended,
   so ask each decision as an Inbox question when the Inbox exists, else `AskUserQuestion`
   (`~/.claude/skills/_shared/inbox.md`, "Decisions during a build chain").

When a fix changes code that the review saw, run `/deep-review single --scope <commit before
the fixes>..HEAD` once (name `default` instead when step 2 used the full panel) on the fixes only. Do not review the whole change again.

## 7. Demo, report and PR

1. When `.workflow/config.json` exists, run `Skill(skill="workflow-post-implementation")` with
   the step 2 review and the QA results as evidence. It chains to `workflow-finish`.
2. Freeze the commit SHA. Every result in the report names this SHA.
3. **Prove each requirement.** Write the lines of the `qa` and `review` proofs to
   `$RUN_DIR/evidence.tsv` as `ship-it/references/proofs.md` describes. Then run
   `workflow.sh done <file> proof "$RUN_DIR/evidence.tsv"`. It runs
   `~/.claude/skills/_shared/evidence-check.sh`, which runs each `test` and `command` proof
   itself at HEAD and writes its result. It refuses the step while an id has no line,
   a result other than `pass`, or an older SHA. Only the user can defer an id: write
   `deferred by user: "<their words>"` as its result. Until this step is done, do not tell the
   user that the task is done, works or is finished.
4. When the change adds or alters a feature a person uses, record a narrated demo with the
   `video-demo` skill. Skip it for a refactor, a lone migration or an internal API, and say
   why.
5. Start the report of section 8 in the background: one agent writes `how.md`, and the page
   waits for the PR. Do not wait for it. Go to step 6.
6. **Human review in Lynceus.** Present the change with the `lynceus:review` skill
   (the `lynceus` plugin; Codex calls it `$lynceus:review`).
   Use the frozen SHA as `--head`, the PR base as `--base`, and `$RUN_DIR/lynceus` as the run
   folder. Write its `plan.md` from the plan and the evidence of step 3. Then act on the
   feedback that the command prints:
   - `approve`: run each `followUps` skill in order, then continue to step 7.
   - `request-changes`: send every comment to section 6, with its file and line anchor.
     After the fix, run section 2 on the new commits, freeze the new SHA, and present again.
   - `cancel` (discard): stop the chain and ask the user what to do.
   Skip this step only when the user said they will not review this change (for example "eu
   nao vou aprovar, tu aprova"). Then write `Lynceus skipped: "<their words>"` in
   `$RUN_DIR/decisions.md`. In delegate mode the review moves after the PR (`_shared/delegate.md`).
7. Run `/ship-it`, with its watch. It attaches the screenshots and the demo with `gh --attach`,
   opens the PR, and watches it as Phase 5 of `~/.claude/skills/ship-it/SKILL.md`
   describes: review comments go to `address-pr-comments`, failing checks to systematic
   debugging, until the PR merges or closes. Mark the `pr` step done with the PR URL when the
   PR is open.

## 8. Deliver the report

Finish the report after the PR is open and the active watch ends, so it shows the final CI
state. Then add `Run report: <link>` to the PR body.

`/deep-execute` builds its report with `build-run-report.sh`. That script reads the lane
records of a run (`manifest.json`, `events.jsonl`, `decision.sh` output), which options B, C
and D do not write. For options B, C and D, write `$RUN_DIR/report/index.html` yourself.

First write `$RUN_DIR/how.md`, so the user can hold the change in mind without reading the
code. Start one read-only agent with the brief below and save its answer. Under Claude Code,
use `Agent(subagent_type="general-purpose")` without `model`. Under Codex, use one read-only
subagent. Present its text as it is, with light edits only.

> You write an architectural explanation for a senior engineer who knows the product but has
> not read this code. Read the diff from <base> to <HEAD> and the code around it, read-only.
> Explain: the subsystem and its parts; the runtime flow before and after the change, step
> by step, with `file:line`; the data shape that the change adds or changes; where each new
> piece lives and why there; and what the change does not touch. Compare the build with
> `## How it will work` in `acceptance.md` and name each difference. Add one Mermaid
> flowchart of the new flow. Use 600 words or fewer.

The report is one self-contained page with these sections:

1. **Summary** — what was built, the ticket, the branch, the frozen SHA.
2. **How it works** — the text of `how.md`, with its Mermaid flowchart rendered.
3. **Requirements** — the ticket coverage table, each row with its proof.
4. **Decisions** — each row of `decisions.md` and each `D-NNN` deviation.
5. **Review** — the findings, what was fixed, and the open findings.
6. **Tests** — the test commands and their results, and each QA scenario with its verdict.
7. **UI parity** — for each element, the artboard and the implementation side by side.
8. **Evidence** — the screenshots and the videos.
9. **Open items** — everything still open, with the reason.

Copy each image and video into `$RUN_DIR/report/media/` and link it by a relative path.

Deliver it so the user sees it:

1. Publish the page as a private artifact with the `Artifact` tool: `file_path` is
   `$RUN_DIR/report/index.html`, and `files` maps each `media/` file. Under Codex, which has
   no `Artifact` tool, run `open "$RUN_DIR/report/index.html"`.
2. Mark the step with `workflow.sh done <file> report "$RUN_DIR/report/index.html"`. The
   script refuses a PR link or a sentence as evidence.
3. Put the artifact link and the absolute path in your final message to the user, and in the
   PR body as `Run report: <link>`.

When the report is delivered, stop each process in `$RUN_DIR/qa/pids` and close the browser
sessions that QA opened: `xargs kill < "$RUN_DIR/qa/pids" 2>/dev/null; rm -f "$RUN_DIR/qa/pids"`.
Stop the environment worker. A QA server left running holds memory for days.

Skip the report only in a plan-only run, where another session builds the change. That
session owns the report. A PR body, a draft PR or pending QA does not replace it: write the
report with the open items marked as open.

After `/ship-it` opens the PR, send the finished-work summary to the Inbox thread of the ticket or
branch: the PR in `pulls`, the QA screenshots in the body, and the report and videos in
`attachments` (`_shared/inbox.md`). Under `/deep-execute`, a fix during the watch still goes to
the owning lane.
