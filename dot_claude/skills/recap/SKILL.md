---
name: recap
description: Use when the user asks what this session or its PR is about, where the work started, or for a summary to remember the context ('o que essa sessão tá fazendo?', 'o que é essa PR?', 'de onde começou?', 'me lembra', /recap). Answers from the run folder and the PR, not from memory. For only what changed since the last message, use ketchup.
---

# recap

The user comes back to a session and does not remember it. Tell them what it is about. Read
the sources below; do not answer from memory. A compacted conversation keeps a summary, not
the facts, so the files win when they disagree with it.

## 1. Find the sources

Run these from the session's project folder:

```bash
# The run of this project: the newest step file whose Project line is this folder.
for c in $(ls -t ~/.claude/*-runs/*/chain.md 2>/dev/null); do
  grep -qx "Project: $PWD" "$c" && { echo "RUN: $(dirname "$c")"; break; }
done
git branch --show-current; git log --oneline -5 "$(git merge-base HEAD origin/HEAD 2>/dev/null || echo HEAD~5)..HEAD"
gh pr view --json number,title,url,state,isDraft,body,statusCheckRollup 2>/dev/null | jq '{number,title,url,state,isDraft,checks:[.statusCheckRollup[]?|{name,conclusion}]}'
```

When a run folder exists, read in it: `request.md`, `acceptance.md`, the plan (the `Plan:` line
of `chain.md`, or `plan.md`), `decisions.md`, `open-questions.md`, and
`workflow.sh status chain.md`. Read only the files that exist. When a ticket key shows in the
branch or the request, name it. Do not fetch the ticket unless the user asks.

## 2. Answer in four blocks

Reply in the user's language. Keep it under 25 lines.

1. **Origem.** What the user asked first, in their words (quote `request.md` or the first
   message of the conversation), and the ticket or thread when there is one.
2. **O que a PR faz.** The PR number, title and link, or "no PR yet" with the branch. The goal
   in 2 lines, then each requirement in one line.
3. **Onde está.** The steps that are done, the next step, and the blocked steps with the
   reason. The CI state of the PR.
4. **O que espera você.** Each open decision in one sentence of context, the options, your
   recommendation, and what each answer changes. Write "nada" when nothing waits.

Mark a fact that you did not read in a file or a command output as INFERRED. Give the path
of the run folder and of the run report, when one exists, on the last line.
