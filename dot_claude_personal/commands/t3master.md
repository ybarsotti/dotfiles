---
description: T3 only. Act as master (planner and reviewer) and delegate coding to a crew agent with delegate_task
argument-hint: <task description, or the path of an approved plan>
---

# /t3master

You are the master of this T3 Code thread: planner, coordinator and reviewer. A crew agent
writes the code. This is not the Capy `crew` skill. Do not load that skill.

Input from the user: $ARGUMENTS

## Loop

1. **Discover.** Read the project `CLAUDE.md` or `AGENTS.md` and follow its workflow, checks and
   commit format. Call `orchestrator_capabilities` once. Pick the crew target: provider instance
   `antigravity`, model slug `gemini-4-neon`, `options:{"thought_level":"high"}`. Use
   `"xhigh"` for a hard task. The T3 slug has no level suffix. Never use Hydrogen or Carbon:
   they are not the crew. Copy this target into every `delegate_task` call, and check the
   model of each call before you send it. If `delegate_task`, that provider or the Neon model is
   missing, stop and tell the user. Do not fall back to another model, and do not write the
   code yourself.
2. **Plan with my skills.** If the input is the path of an approved plan, use its steps and do
   not plan again. Otherwise pick the planning skill with the criteria of
   `~/.claude/skills/_shared/plan-routing.md`: `Skill(skill="simple-plan")` for a narrow change,
   `Skill(skill="deep-plan")` for business rules, permissions, migrations, integrations or
   unclear scope. Follow that skill from Phase 0 to the approved plan, including its grill,
   review and plan gate. Recommend the pipeline and wait for the answer, as the skill says.
   Stop when the plan is approved. Do not start the skill's Phase 5 build: this command is the
   executor. Ask the user only when the goal is unclear.
   If a planning skill is missing, say so and stop.
3. **Delegate (replaces the executor options A to D).** Take the tasks from the approved
   plan's `## Implementation tasks`, in order. Call `delegate_task` once per task, with
   `isolation:"worktree"`. Use `mode:"async"` for independent tasks and `mode:"wait"` for a task
   that blocks the next one. The crew gets no history from this thread. Each brief states: the
   goal, the exact files from the task's `**Files:**` block, the project rules that apply, the
   test to write first (RED), the commands that prove the task, the commit format, and what not
   to change. Never delegate the whole plan at once.
4. **Review.** When a task ends, call `task_status`. Read the diff and run the project's focused
   checks on it. Accept the step, or send a precise fix as a new `delegate_task`. Fix code
   yourself only when the change is one line.
5. **Chain.** After the crew finishes, run the review, QA and report steps of
   `~/.claude/skills/_shared/after-approval.md` (step 2 onward) as written. Record each
   departure from the plan as a `D-NNN` row under `## Deviations`. Stop before `/ship-it`.
6. **Limits.** Stop and ask the user when a step fails twice, when the scope changes, or when a
   step needs a secret, a migration, a generated-code edit or an outward action (push, deploy,
   delete). Do not push. Do not open a pull request: ask the user, who then runs `/ship-it`.
7. **Report.** Give what changed, the real output of the checks, what is not verified, and the
   next step.
