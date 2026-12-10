<div align="center">

<img src="assets/banner.svg" width="100%" alt="dotfiles: one command sets up the whole machine">

[![CI](https://github.com/ybarsotti/dotfiles/actions/workflows/ci.yml/badge.svg)](https://github.com/ybarsotti/dotfiles/actions/workflows/ci.yml)
![chezmoi](https://img.shields.io/badge/managed%20with-chezmoi-4B91F1)
![macOS](https://img.shields.io/badge/macOS-000000?logo=apple&logoColor=white)
![zsh](https://img.shields.io/badge/shell-zsh-89b4fa)

[Install](#install) · [Daily commands](#daily-commands) · [Documentation](#documentation)

</div>

My development machine as code, managed with [chezmoi](https://github.com/twpayne/chezmoi): shell and terminal, Git, packages, and the configuration of Claude Code and Codex. The same repository serves a personal and a work machine.

## Install

```console
sh -c "$(curl -fsLS get.chezmoi.io)" -- init --apply ybarsotti
```

The first run asks for the machine purpose, `personal` or `work`. For `work`, it also asks for the work email and Git username.

## Daily commands

| Command | What it does |
|---|---|
| `chezmoi diff` | Shows what `apply` would change. Run it first. |
| `chezmoi apply -v` | Makes the home directory match the repository. |
| `chezmoi update` | Pulls the latest changes and applies them. |
| `chezmoi edit ~/.zshrc` | Edits the source of a managed file. |
| `chezmoi add <file>` | Starts to manage a file. |
| `chezmoi forget <file>` | Stops managing a file and keeps it in the home directory. |
| `chezmoi status` | Lists the files that differ from the repository. |
| `chezmoi cd` | Opens a shell in the source directory. |

> [!WARNING]
> `chezmoi remove <file>` deletes the file from the repository **and** from the home directory.
> `chezmoi purge` removes everything that chezmoi manages.

<details>
<summary><b>Justfile commands</b> (run <code>just</code> for the full list)</summary>

<br>

- **`just check`** - Run all validations (shellcheck, yamllint, gitleaks)
- **`just diff`** - Show what changes chezmoi would make
- **`just apply`** - Apply dotfiles to home directory
- **`just update`** - Update from git and apply
- **`just status`** - Check status of managed files
- **`just update-gh-extensions`** - Upgrade all `gh` CLI extensions (the installer is `run_once_`, so
  extensions otherwise stay pinned at their setup-time version — `gh dash` sat on v4.22.0, which
  panics on startup under Wave). Also runs as part of `just full-update`.
- **`just install-hooks`** - Install pre-commit hooks
- **`just pre-commit`** - Run pre-commit hooks on all files
- **`just test-deep-pipeline`** - Run the deep-plan / deep-execute / deep-review shell test suites (see "Deep-* Agent Pipeline" under Claude Code, below)
- **`just format`** - Format all shell scripts and YAML files
- **`just clean`** - Clean up temporary files and caches
- **`just info`** - Show system information
- **`just stats`** - Show repository statistics

</details>

## Documentation

| Document | What it covers |
|---|---|
| [docs/tools.md](docs/tools.md) | Every installed tool and package, by category, and the Homebrew tap trust |
| [docs/configuration.md](docs/configuration.md) | Cursor, Git, Zsh, Tmux, Wave Terminal, the agent group chat and pre-commit |
| [docs/agent-pipeline.md](docs/agent-pipeline.md) | Claude Code, the planning and build chain, its execution order, hooks and machine limits |
| [docs/skills-map.md](docs/skills-map.md) | The generated map of skills, commands and agents. Open `docs/skills-map.html` for the browsable site |
| [docs/mcp-servers.md](docs/mcp-servers.md) | MCP servers and the browser tools |
| [docs/git.md](docs/git.md) | P4Merge and the Git aliases |
| [docs/troubleshooting.md](docs/troubleshooting.md) | Fixes for common problems |
| [docs/docker-compose.md](docs/docker-compose.md) | Local Docker Compose services |
