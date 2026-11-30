---
name: blast-radius
description: "Use when the user asks what a change could break outside its diff, or does not trust a small diff ('o que isso pode quebrar?', 'blast radius'). Finds the effects beyond the diff and proves the one safety fact by running real code."
---

# blast-radius

This skill is a thin entry point to the pstack `blast-radius` skill. pstack marks its skills
user-only, so the model and the prompt router cannot start them. This copy can be started.

1. Find the newest pstack copy:
   `ls -d ~/.claude/plugins/cache/cursor-plugins/pstack/[0-9]*/skills/blast-radius/SKILL.md | sort -V | tail -1`
2. Read that file in full.
3. Follow it exactly, with the user's message as its input.

When the command prints nothing, pstack is not installed. Tell the user to install
`pstack@cursor-plugins`, and stop.
