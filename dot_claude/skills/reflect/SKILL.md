---
name: reflect
description: "Use when the user asks to reflect on this session, to learn from it, or to turn the corrections of this chat into skill edits ('reflete', 'o que aprendemos?'). Routes each durable lesson to a concrete edit of an existing skill."
---

# reflect

This skill is a thin entry point to the pstack `reflect` skill. pstack marks its skills
user-only, so the model and the prompt router cannot start them. This copy can be started.

1. Find the newest pstack copy:
   `ls -d ~/.claude/plugins/cache/cursor-plugins/pstack/[0-9]*/skills/reflect/SKILL.md | sort -V | tail -1`
2. Read that file in full.
3. Follow it exactly, with the user's message as its input.

When the command prints nothing, pstack is not installed. Tell the user to install
`pstack@cursor-plugins`, and stop.
