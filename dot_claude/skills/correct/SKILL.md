---
name: correct
description: "Use when the user corrects the same agent mistake again, or asks to stop a repeated mistake in this repo for good ('de novo isso', 'para de fazer X'). Makes the mistake impossible through architecture, types, a lint, or a test, and proves the check on a real past mistake."
---

# correct

This skill is a thin entry point to the pstack `correct` skill. pstack marks its skills
user-only, so the model and the prompt router cannot start them. This copy can be started.

1. Find the newest pstack copy:
   `ls -d ~/.claude/plugins/cache/cursor-plugins/pstack/[0-9]*/skills/correct/SKILL.md | sort -V | tail -1`
2. Read that file in full.
3. Follow it exactly, with the user's message as its input.

When the command prints nothing, pstack is not installed. Tell the user to install
`pstack@cursor-plugins`, and stop.
