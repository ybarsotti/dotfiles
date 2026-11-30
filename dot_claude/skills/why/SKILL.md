---
name: why
description: "Use when the user asks why something works the way it does, why a choice was made, the design rationale, the history of a regression, or a postmortem ('por que isso é assim?'). Returns a cited read on decisions and tradeoffs. For runtime behavior use how."
---

# why

This skill is a thin entry point to the pstack `why` skill. pstack marks its skills
user-only, so the model and the prompt router cannot start them. This copy can be started.

1. Find the newest pstack copy:
   `ls -d ~/.claude/plugins/cache/cursor-plugins/pstack/[0-9]*/skills/why/SKILL.md | sort -V | tail -1`
2. Read that file in full.
3. Follow it exactly, with the user's message as its input.

When the command prints nothing, pstack is not installed. Tell the user to install
`pstack@cursor-plugins`, and stop.
