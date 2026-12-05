---
name: ground
description: Use when the user asks a factual question about a specific system, app, repository, integration, token, API or tool, such as what it can see or do, where a value comes from, or why it behaves a certain way ('ele vê DM?', 'como o X lê o Slack?', 'de onde vem isso?'). Reads the source before the answer, and marks each claim READ or INFERRED.
---

# ground

Answer from the source, not from memory or from the name of a thing. A wrong answer about a
system costs the user more than a slow answer.

1. **Find the right instance.** List each checkout, deployment or config that the question can
   mean: a local copy and a team copy, a fork, a work machine and a personal machine. Search
   for them (`ls ~/Developer`, `orca worktree list`, `git remote -v`). When more than one
   matches, answer for the one the user runs, and name it. When you cannot tell, ask.
2. **Read before you answer.** Read the code path, the config and the docs of that instance.
   A variable name, a file name or a comment is not proof: read where the value is set and
   where it is used. Check the type or the shape of a secret without printing its value.
3. **A "no" needs more proof than a "yes".** Before you say that a system cannot or does not
   do something, find the code that limits it. When you find no such code, say "I found no
   code that does X", not "it does not do X".
4. **Answer with sources.** Put `file:line`, a doc link or a command output next to each
   claim. Mark the claim READ. Mark a claim that you did not check INFERRED, and say what to
   read to check it. Never state an INFERRED claim as a fact.
5. **When the user pushes back,** read again in the instance that the user means, before you
   defend the first answer.
