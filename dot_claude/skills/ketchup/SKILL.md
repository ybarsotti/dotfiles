---
name: ketchup
description: "Use when the user comes back and asks to be caught up on this chat: what changed since their last message and what waits on them ('me atualiza', 'onde paramos?', 'catch me up'). Lists each pending decision with what the user needs to decide it."
---

# ketchup

This skill is a thin entry point to the pstack `ketchup` skill. pstack marks its skills
user-only, so the model and the prompt router cannot start them. This copy can be started.

1. Find the newest pstack copy:
   `ls -d ~/.claude/plugins/cache/cursor-plugins/pstack/[0-9]*/skills/ketchup/SKILL.md | sort -V | tail -1`
2. Read that file in full.
3. Follow it exactly, with the user's message as its input.

When the command prints nothing, pstack is not installed. Tell the user to install
`pstack@cursor-plugins`, and stop.
