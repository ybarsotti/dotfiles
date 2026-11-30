---
name: how
description: "Use when the user asks how a subsystem or flow works, wants a code walkthrough before a change, or asks where code should live and which layer owns it ('como isso funciona?', 'onde isso deveria ficar?'). For motivation use why."
---

# how

This skill is a thin entry point to the pstack `how` skill. pstack marks its skills
user-only, so the model and the prompt router cannot start them. This copy can be started.

1. Find the newest pstack copy:
   `ls -d ~/.claude/plugins/cache/cursor-plugins/pstack/[0-9]*/skills/how/SKILL.md | sort -V | tail -1`
2. Read that file in full.
3. Follow it exactly, with the user's message as its input.

When the command prints nothing, pstack is not installed. Tell the user to install
`pstack@cursor-plugins`, and stop.
