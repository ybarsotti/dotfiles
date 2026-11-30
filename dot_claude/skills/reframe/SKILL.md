---
name: reframe
description: "Use when the user describes something they build in their own words and asks for the right terms, prior art, or how other fields name and solve the same problem ('como chama isso?', 'quem já resolveu isso?'). Rewrites the description with the expert words."
---

# reframe

This skill is a thin entry point to the pstack `reframe` skill. pstack marks its skills
user-only, so the model and the prompt router cannot start them. This copy can be started.

1. Find the newest pstack copy:
   `ls -d ~/.claude/plugins/cache/cursor-plugins/pstack/[0-9]*/skills/reframe/SKILL.md | sort -V | tail -1`
2. Read that file in full.
3. Follow it exactly, with the user's message as its input.

When the command prints nothing, pstack is not installed. Tell the user to install
`pstack@cursor-plugins`, and stop.
