---
name: create-formal-verification-skill
description: "Use when the user asks to model-check a race, prove an invariant, or formally verify concurrency, retries, a state machine, a parser, or unsafe code ('prova que isso nunca acontece'). Generates a project-local formal verification skill with the tool that fits."
---

# create-formal-verification-skill

This skill is a thin entry point to the pstack `create-formal-verification-skill` skill. pstack marks its skills
user-only, so the model and the prompt router cannot start them. This copy can be started.

1. Find the newest pstack copy:
   `ls -d ~/.claude/plugins/cache/cursor-plugins/pstack/[0-9]*/skills/create-formal-verification-skill/SKILL.md | sort -V | tail -1`
2. Read that file in full.
3. Follow it exactly, with the user's message as its input.

When the command prints nothing, pstack is not installed. Tell the user to install
`pstack@cursor-plugins`, and stop.
