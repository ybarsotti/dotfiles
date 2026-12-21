# Running these skills in Capy

The user left Orca on 2026-12-21 and works in Capy and T3 Code. Any "Orca worker" step in a
skill means a Capy crew thread here.

These skills were written for Claude Code. A Capy thread on this computer can run them,
because it reads `~/.claude/skills/` through the shell. Read this file before the skill.
When the skill and this file disagree, this file wins inside Capy.

Capy's own orchestration comes first. These skills add to it and never replace it:

- Captains, crew threads and their messages, subagents, plan mode (`/plan`), Needs you and
  `request_decision`, issues, automations, built-in skills and Capy's pull request tool.
- When a skill step conflicts with how Capy coordinates, follow Capy. Mark the step `skip`
  with the reason, and go on with the next step.

## What works without change

- Shell scripts: `workflow.sh`, `plan-stamp.sh`, `evidence-check.sh`, `record.sh`.
- Local CLIs: `gh`, `plannotator`, `claude -p`, `codex exec`, `test-local`.
- The git hooks in `~/.config/git/hooks`. They run the layer check before each commit and
  push-guard before each push. A hook never holds work back: the crew skill lists the escapes.

## Installed skills

My Claude Code skills are installed on this computer, in `~/.claude/skills/`. Each one also has
a stub in my Personal drive, so it shows as `$<name>`. When a repository workflow asks whether a
skill is installed, such as `implement` for `fb-execute-plan`, the answer is yes. Read
`~/.claude/skills/<name>/SKILL.md` and use it. Do not stop to ask for another engine.

## What changes

| The skill says | In Capy, do this |
|---|---|
| Start an Orca worker, or use the `Agent` tool | Start a Capy subagent. Use a Fresh machine for an agent that writes code, Shared for a read-only agent. |
| An agent file in `~/.claude/agents` (`implementer-backend`, `fixer`, `qa-ui` ...) | A role skill of the same name in the Personal drive, made by `capy-skill-stubs`. The Captain names it in the brief (`$implementer-backend`). The thread reads it and applies the role itself, or hands it to a Capy subagent. |
| Start a separate workstream | Ask the Captain for a crew thread. A crew thread never starts another crew thread. |
| `model: "opus"`, or Sonnet by default | Set the model of each crew thread and subagent explicitly. Plans and designs: Opus 5.6 (Codex: `gpt-6.2-sol`). Code, fixes, QA and review: Sonnet 5.6 (Codex: `gpt-6.1-terra`). The `captain` skill defines a complex task. |
| `AskUserQuestion` | Use Capy's `request_decision` (Needs you). A crew thread asks through its issue and the Captain. |
| `plannotator annotate --gate` | Run it. It opens a browser on this computer. When it fails, show the plan path and ask in the thread. |
| A Stop hook blocks the turn while a step is open | The `claude-hooks` Capy plugin (`~/.config/capy-plugins/claude-hooks`) does the same: its `stop` hook sends the thread back to work while the step file of its worktree has an open step, at most 3 times per turn. Before you end a turn, run `workflow.sh status`. Mark each finished step `done`, and each waiting step `wait` or `block`, with the reason. |
| A PreToolUse or PostToolUse hook checks the edit | The `claude-hooks` plugin runs the same scripts from `~/.claude/hooks`: the push, stdin and Mermaid guards before a shell command, the plan path guard before an edit, and the layer check and formatter after an edit. The git hooks check again at commit time. Read `_shared/code-standards.md` before you write code. |
| `/ship-it` opens the PR | Run `/ship-it` in full: the body with the requirements matrix, the Mermaid flow and the verification, the review pass, and the chain gate that refuses a PR before the review and QA ran. Replace only its last action: open the PR with Capy's pull request tool, as ready for review, with the exact title and body that `/ship-it` wrote. Never write the body by hand and never use `gh pr create`: a PR from `gh` loses its link to the thread, so Capy cannot track it. To fix a PR that is open without the `/ship-it` body, run `/ship-it --update`. |

## The code standards

A Capy thread does not load the Claude Code agents, so it must read the rules itself. Before a
thread writes, plans or reviews code, it reads `~/.claude/skills/_shared/code-standards.md`.
Every subagent and crew brief that touches code says to read it too. A broken standard is HIGH.
When I correct something twice, add the rule to that file in the same change.

## Demo voice

For standalone English narration, use the `video-demo` skill's Kokoro script and the
preferred `af_heart` voice. The existing video template still uses `edge-tts` because
it requires word-level timings. Do not substitute audio without verified timing.

## After the pull request opens

Capy owns the pull request from here. It wakes the thread when a CI result, a human review or
a merge conflict arrives, and the thread fixes it.

- Do not poll CI in a loop, and do not run the `/ship-it` watch loop. Capy does not always wake a
  thread. After every push, start one background command that watches the PR, mark the `ci`
  step `wait` with the PR link, and end the turn. The exit of that command wakes you with the
  result. A red check is yours to fix in the same turn: read the log, fix, push, watch again.
  A scheduler also nudges a thread whose PR is red.
- When the git `pre-push` hook refuses a docs-only push while CI runs, wait for that wake-up.
  Then push the evidence once.
- Merge only when the user asks for that merge in the thread.

## Which plan

Capy's built-in `plan` skill runs only when the user's message starts with `/plan`. For any
other code change, follow the route of `_shared/plan-routing.md`: `$quick`, `$simple-plan`,
`$deep-plan` or `$hotfix`. Each one plans, builds with TDD, reviews, runs QA and opens the PR.

## Issues

When the thread belongs to a Captain, its Capy issue is the task record. Put the plan path,
the PR link and the open questions on the issue. Change no Praxis task.
