---
name: sharpen
description: "Use when the user asks to sharpen, deepen or rewrite a task or prompt before work starts ('melhora esse prompt', 'deixa essa task mais precisa'). Makes the task deeper, not bigger, then rewrites the prompt."
---

# sharpen

This skill is a thin entry point to the pstack `sharpen` skill. pstack marks its skills
user-only, so the model and the prompt router cannot start them. This copy can be started.

1. Find the newest pstack copy:
   `ls -d ~/.claude/plugins/cache/cursor-plugins/pstack/[0-9]*/skills/sharpen/SKILL.md | sort -V | tail -1`
2. Read that file in full.
3. Follow it exactly, with the user's message as its input.

When the command prints nothing, pstack is not installed. Tell the user to install
`pstack@cursor-plugins`, and stop.
