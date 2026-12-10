# Running these skills in Capy

These skills were written for Claude Code. A Capy thread on this computer can run them,
because it reads `~/.claude/skills/` through the shell. Read this file before the skill.
When the skill and this file disagree, this file wins inside Capy.

## What works without change

- Shell scripts: `workflow.sh`, `plan-stamp.sh`, `evidence-check.sh`, `record.sh`.
- Local CLIs: `gh`, `plannotator`, `claude -p`, `codex exec`, `test-local`.
- The git hooks in `~/.config/git/hooks`. They run the layer check before each commit and
  push-guard before each push. Never pass `--no-verify`.

## What changes

| The skill says | In Capy, do this |
|---|---|
| Start an Orca worker, or use the `Agent` tool | Start a Capy subagent. Use a Fresh machine for an agent that writes code, Shared for a read-only agent. |
| Start a separate workstream | Ask the Captain for a crew thread. A crew thread never starts another crew thread. |
| `model: "opus"`, or Sonnet by default | Set the model of each crew thread and subagent explicitly. Plans and designs: Fable 5.2 for a complex task, else Opus 5.5 (Codex: `gpt-6.2-sol`). Code, fixes, QA and review: Sonnet 5.5 (Codex: `gpt-6-astra`). The `captain` skill defines a complex task. |
| `AskUserQuestion` | Ask in the thread. A crew thread asks through the Captain's Needs you card. |
| `plannotator annotate --gate` | Run it. It opens a browser on this computer. When it fails, show the plan path and ask in the thread. |
| A Stop hook blocks the turn while a step is open | The `claude-hooks` Capy plugin (`~/.config/capy-plugins/claude-hooks`) does the same: its `stop` hook sends the thread back to work while the step file of its worktree has an open step, at most 3 times per turn. Before you end a turn, run `workflow.sh status`. Mark each finished step `done`, and each waiting step `wait` or `block`, with the reason. |
| A PreToolUse or PostToolUse hook checks the edit | The `claude-hooks` plugin runs the same scripts from `~/.claude/hooks`: the push, stdin and Mermaid guards and the rtk rewrite before a shell command, the plan path guard before an edit, and the layer check and formatter after an edit. The git hooks check again at commit time. Read `_shared/code-standards.md` before you write code. |
| `/ship-it` opens the PR | Follow the `pr-description` skill. It is the only way to open a PR. Open it as a normal PR, not a draft. |

## Issues

When the thread belongs to a Captain, its Capy issue is the task record. Put the plan path,
the PR link and the open questions on the issue. Change no Praxis task.
