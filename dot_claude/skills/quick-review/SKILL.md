---
name: quick-review
description: Use when invoked via /quick-review or $quick-review, or when the user asks for a single-agent code review of a branch, a PR or a range. One-agent code review with the user's standards, plus a "why this and not the simpler way" check of each choice
---

# /quick-review

Run one `quick-reviewer` agent on a diff and show its report. It applies the checklists of
the `/deep-review` personas, the structure bar, and the decision check: for each choice a
reader would question, the simpler alternative and whether the choice is justified.

**Arguments:** the text after the command: empty, a PR number or URL, or a git range.

## Steps

1. Find the target from the arguments:
   - empty: the current branch against its base (`origin/HEAD`, or the PR base when the
     branch has a PR);
   - a number or a PR URL: that pull request;
   - a ref or a range: that diff.
2. Find the plan, when one exists: the newest `plan.md` in a run folder of this project, or
   the PR body. Otherwise pass the ticket or the commit messages as the goal.
3. Start the agent:
   - **Claude Code:** `Agent(subagent_type="quick-reviewer")`. Do not pass `model`.
   - **Codex:** start the `quick-reviewer` subagent on `gpt-6.1-terra`, read-only, with this
     brief: "Read `~/.claude/agents/quick-reviewer.md` and follow it."
   Give it the base or the PR number, the plan or the goal, and the changed files. Leave out
   workflow folders (`.workflow/`, `.<name>workflow/`).
4. Show the report as it is: the findings, the `## Decisions` table, the open questions and
   the count line. Do not fix anything unless the user asks.
