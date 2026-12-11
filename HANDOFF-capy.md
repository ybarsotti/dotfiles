# Handoff: finish the Capy setup on this computer

Read this file in full, then do the steps in order. This file is temporary: the last step deletes it.

## Context

The user set up Capy (capy.ai) on another computer and now moves to this one. Capy is the agent app on trial.
Everything tied to the Capy account is done once and already works here. Do not redo it:

- the Personal drive: `AGENTS.md` and the skill stubs;
- the MCP servers added as "Only you", and the commit author setting;
- the domain Captains.

What stays per computer is below. Never print a token, a key or a secret. Never put one in a file or in argv.

## Steps

1. **Dotfiles.** Run `chezmoi diff`, then `chezmoi update`. Never apply these files with chezmoi: `~/.claude/settings.json`, `~/.codex/config.toml`, `~/.codex/hooks.json`, `~/.gitconfig`. Edit them by hand if they differ, with a backup. Use targeted `chezmoi apply` only.
2. **Capy app.** Check that `~/.capy` exists. If it does not, tell the user to install the Capy desktop app, sign in with the same account, and pair this computer in Settings → Devices. Each repository needs a linked folder on this computer, or its threads cannot run here.
3. **STDIO MCP commands.** Capy runs these on the machine of the thread. Check that each one exists at the path the Capy server uses: `/opt/homebrew/bin/npx`, `gitnexus`, `serena-mcp`, `obscura`, `clarity-mcp`, `~/.local/bin/barso-mcp`. Report each missing command. Install nothing without the user's word. The home folder path must match the path in the Capy server settings.
4. **Atlassian login.** The token lives in `~/.mcp-auth` and is per computer. Ask the user to run, with the `!` prefix: `/opt/homebrew/bin/npx -y mcp-remote https://mcp.atlassian.com/v2/mcp`. A browser opens. When the terminal shows "Proxy established successfully", press Ctrl+C.
5. **Slack reads.** Capy has no Slack connection for the work workspace. A thread reads Slack with `claude -p "<question>"`, which uses the Claude Code Slack login. Check that Claude Code on this computer is signed in to Slack.
6. **Skill stubs.** Run `capy-skill-stubs`. It writes the upload folder `~/.local/state/capy-drive-upload/skills`. If the skills on this computer match the ones on the other one, run `capy-skill-stubs --done` and stop. If it lists new skills, tell the user to drag that folder into the Personal drive on capy.ai/drive, then run `--done`.
7. **Plugin hooks.** The plugin `dot_config/capy-plugins/claude-hooks` does not import yet. The GitHub import fails with `extensions["ai.capy"]: Expected no excess property at ["hooks"]`, and `plugin_save` is missing in device threads. A support request is open. If the user says it is fixed, import it, then approve the hooks in Settings → Devices → this computer → Plugin hooks. Approval is per computer.
8. **Captains.** A Captain runs on one device at a time (Profile → Crew runs on). To run one here, use "Continue on" for that Captain. Never run the same Captain on two computers at once.
9. **Check.** In a new Capy thread on this computer, ask it to list the `$` skills, the MCP servers it can call, and whether the hooks are active. Expect the skills and the MCP servers. Expect no hooks until step 7 is done.

## Last step: remove this file

When the user confirms the setup works, delete this file and push:

```
git -C "$(chezmoi source-path)" rm HANDOFF-capy.md
git -C "$(chezmoi source-path)" commit -m "chore: remove the Capy handoff after the setup on the second computer"
git -C "$(chezmoi source-path)" push --no-verify
```
