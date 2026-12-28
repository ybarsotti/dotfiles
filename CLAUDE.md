# CLAUDE.md

Dotfiles for macOS, managed with [chezmoi](https://github.com/twpayne/chezmoi). The README only indexes `docs/`; package and tool notes live in `docs/tools.md`.

## Rules

- Run `chezmoi diff` before `chezmoi apply`. Apply only the targets you changed (`chezmoi apply --force <file>`), because a full apply reruns install scripts and overwrites live configs. After you change a script, apply that script.
- Edit the source (`chezmoi edit <target>`), then commit and push from this directory.
- A package goes in `.chezmoidata/packages.yaml`, in the most specific category. Describe it in `docs/tools.md`. The `run_onchange_*` scripts install it.
- A file that differs per machine is a `.tmpl` that branches on `.machine.purpose` (`personal` or `work`).
- MCP servers live in `.chezmoidata/mcp-server.yml` as `shared`, `personal` or `work`. `dot_claude/mcp_servers.json.tmpl` merges `shared` with the section of the machine.
- For anything about Claude Code (MCP, plugins, hooks, settings, commands), ask first: "Isso é para a máquina pessoal, de trabalho, ou ambas?". The answer decides which template branch gets the change.

## Two Macs share this repo

The user edits dotfiles on a work MacBook and on a Mac mini, and an agent runs on each. They coordinate through `origin/main`, not through a message.

- Before you change anything, run `git fetch` and compare `HEAD` with `@{u}`. When the remote is ahead, pull first with `git pull --rebase`, then apply only the targets that changed.
- Commit and push each finished change at once, so the other Mac can pull it. A push rejected because the remote moved means: `git pull --rebase`, then push again.
- A change that only fits one Mac (a path, a work server, a token) stays out of the repo. Say so in the commit message of the related change.
- After a pull that changes a target, apply that target (`chezmoi apply --force <file>`). Never apply `~/.claude/settings.json`, `~/.codex/config.toml`, `~/.codex/hooks.json` or `~/.gitconfig` from a pull: merge them by hand.
- Tell the user, in one line, which commits came from the other Mac and what you applied.

## Orca and Capy are retired

The user left Orca on 2026-12-21 and Capy on 2026-12-28, and works in T3 Code. The Orca and Capy text in skills and hooks stays but is dormant. Do not start Orca workers or Capy threads. Delegate through T3 `delegate_task`.

## Commands and skills also reach Codex

- `~/.claude/commands` is the one source of slash commands. `run_after_14_sync_codex_prompts` copies them to `~/.codex/prompts`. Do not add a second copy.
- `dot_claude/skills` is the one source of skills. `run_after_18_sync_codex_skills` copies each skill to `~/.agents/skills`, and the next apply overwrites that copy. Edit only the source.
- Copy real files, never symlinks: Codex skips a symlinked prompt without an error (openai/codex#3637).
- A plugin's skills do not travel. Install the plugin on the Codex side in `run_onchange_after_15_install_codex_plugins`, using `codex plugin list` to find `name@marketplace`.
- Codex has no `Workflow` tool and no ultracode effort. When a skill step needs a tool Codex lacks, state the Codex path next to the Claude Code one.

## Checks before a push

`just validate` runs lint (shellcheck, yamllint, gitleaks), the pre-commit hooks and the Docker tests (`test-fresh`, `test-idempotency`). CI runs the same three jobs on `main`. The Docker tests set `CODESPACES=true` and skip externals and encrypted files, so macOS-only scripts must stay no-ops on Linux behind `{{ if eq .chezmoi.os "darwin" }}`.

# GitNexus MCP

This project is indexed by GitNexus as **chezmoi** (421 symbols, 530 relationships, 12 execution flows).

## Always Start Here

1. **Read `gitnexus://repo/{name}/context`** — codebase overview + check index freshness
2. **Match your task to a skill below** and **read that skill file**
3. **Follow the skill's workflow and checklist**

> If step 1 warns the index is stale, run `gitnexus analyze` in the terminal first.

## Skills

| Task | Read this skill file |
|------|---------------------|
| Understand architecture / "How does X work?" | `.claude/skills/gitnexus/gitnexus-exploring/SKILL.md` |
| Blast radius / "What breaks if I change X?" | `.claude/skills/gitnexus/gitnexus-impact-analysis/SKILL.md` |
| Trace bugs / "Why is X failing?" | `.claude/skills/gitnexus/gitnexus-debugging/SKILL.md` |
| Rename / extract / split / refactor | `.claude/skills/gitnexus/gitnexus-refactoring/SKILL.md` |
| Tools, resources, schema reference | `.claude/skills/gitnexus/gitnexus-guide/SKILL.md` |
| Index, status, clean, wiki CLI commands | `.claude/skills/gitnexus/gitnexus-cli/SKILL.md` |

<!-- gitnexus:end -->
