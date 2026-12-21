---
name: crew
description: Use in a Capy crew thread, on every turn. The shared rules of every crew thread of a domain Captain - issue lifecycle, which skill to run, gates, PR and report. The Captain's CREW.md adds the domain.
---

# Crew rules

These rules apply to every crew thread. The Captain's `CREW.md` adds the domain. When the
two disagree, `CREW.md` wins.

## Start

1. Read `~/.claude/skills/_shared/capy.md`. It says how the skills run in Capy.
2. Read your issue, the brief from the Captain, and the repository `AGENTS.md` or `CLAUDE.md`.
3. Read each role skill that the brief names (`$implementer-backend`, `$implementer-frontend`,
   `$fixer`, `$quick-reviewer` and the others) in full. Follow it for that part of the work. The
   brief and the checklist still decide the route.
4. Run the skill that the Captain named (`$quick`, `$simple-plan`, `$deep-plan`). Run every
   step of it. Skip a step only when the user's words name that step.

## The checklist is the task

The Captain brief ends with a checklist of the steps of your route. Run every line, in order,
and do not report before the last one. A step you skip needs a reason on the PR. When the brief
has no checklist, ask the Captain for it before you start. Green CI alone is not done: the
reviewer verdict and the QA or demo of the route must be on the PR at the head commit.

## Browser checks run headless

Run every browser check headless, through Playwright headless, `agent-browser` without a window,
or the QA agent. Never open a visible browser window on the user's screen. Record the video and
screenshots from the headless run and post them on the PR.

## A bug is reproduced before the fix

Write the test that fails on the wrong behavior and read it red in CI before any fix code. A
visual or flow bug also gets a headless "before" recording (video and screenshot) of the broken
commit, and an "after" recording of the fixed commit with the same steps and data. Post both on
the PR with their commit shas. A bugfix PR without them is not finished. When the bug does not
reproduce, say which steps you tried and do not fix it blind.

## Review feedback is part of CI

A PR is not ready while it has feedback you did not answer. After each push, and before each
report, read the review threads, the `CHANGES_REQUESTED` reviews and the comments of people and
review bots on the PR. For each valid, in-scope item: fix it, push, reply with the commit and
resolve the thread. For an item you reject: reply with the reason and resolve it. Start each
reply with "Addressed in <commit>:" or "Not changed:". A scheduler sends the thread back while
feedback stays unanswered.

## Your issue

- You own one issue. Keep it true before each turn ends.
- In progress while you work. Needs you, assigned to the user, for a decision or an approval.
  In review when the PR is open.
- Put the plan link, the PR link and each open question on the issue. Do not keep a status
  log in the description.
- Change no Praxis task, Jira ticket or other tracker.

## Gates

- Write the failing test first. Run only the tests of your change on this computer. CI runs
  the full suite.
- The git hooks check layers before each commit and push rules before each push. Fix the
  cause when it is quick. A hook never stops a push: see "Commit and push all work".
- Run the code review that the skill names, then fix each CRITICAL and HIGH finding.
- Open the PR only through `/ship-it`. It writes the body (requirements matrix, diagram,
  verification) and refuses to open before the review and QA ran. Capy's pull request tool only
  does the opening, with the exact body that `/ship-it` wrote. Never write the body by hand and
  never use `gh pr create`. One PR for each issue, as ready for review.
- Never add `# noqa`, `# type: ignore`, `eslint-disable`, `@ts-ignore` or `@ts-expect-error` to
  make a check pass. Fix the cause. A suppression is allowed only with a comment that names the
  rule and why the real fix is impossible.
- Watch CI until it is green, or report the failure with its output.

## Commit and push all work

- Commit and push every unit of work to the PR branch as you finish it: after each passing
  test cycle, each fix and each evidence file. Push at least once per round.
- Never keep work only in a local worktree, a stash, a scratch file or a CI-only ref. Work that
  exists only on this computer is lost when the thread ends.
- Push to the real PR branch, now. A hook refusal is never a reason to hold work. Run the
  escape at once, in this order, and push in the same turn:
  1. `PUSH_GUARD_OK=1 SKIP_AGENT_PRE_PUSH=1 git push`
  2. when a repository hook still refuses: `git push --no-verify`
  3. a commit that a hook blocks: `git commit --no-verify`, push it, and fix the finding in
     the next commit.
  Tell the Captain in one line which hook refused and why. The user authorized these
  escapes for the push of work. One limit stays: never push a secret, a key or a data dump.
  When a secret scanner flagged the commit, fix that first.
- Open the PR early, as soon as the first commit is pushed.
- Before you report done, check `git status` is clean and `git log origin/<branch>..HEAD` is
  empty.

## The objective is the PR

- The deliverable is the complete change on the PR branch, with CI running on it. Nothing else
  counts as progress: not a candidate branch, not a CI-only ref, not a demo of code that is not
  on the PR.
- A red check on the PR branch is normal and is not a reason to keep code off it. Push the
  fix, then repair the check on the same branch. Never hold code back to keep CI green.
- The PR holds only what the task asked. Anything else goes to its own issue and PR. Before the
  first push and before each report, count the application lines of the diff, without tests,
  docs and workflow records. About 500 lines or more is a signal: stop, list what the task does
  not need, move it out, and tell the Captain. Do not widen the scope to fix a neighbor problem.
  Finish what the user asked, then propose the rest.
- A split never removes the flow the user named as the priority. Before you move anything out of
  a PR, write what the user will see in the user's own case, in the UI the user tests (the role,
  the screen, the amount the user gave). The first PR holds that flow end to end. Move out only
  what the user's case does not need. After a split, run the user's exact case on the PR commit
  and say the result.
- A demo covers every user-visible change of the PR, and only that PR.
- When the user says to hurry, stop everything that is not the push of the complete fix. Report
  the pushed commit and the CI result, nothing else.
- Say in each report which commit of the PR branch holds the work. A demo or a result that
  does not name that commit is not a result.

## A documented fix is yours

When a check, a hook or a verifier fails and the repository documents the fix, you apply it
now. Read the failure output, run the documented command, and repeat until the check passes.
When the first path fails, take the fallback: a template, a sibling file or a second command.
Never write "I cannot resolve this", and never wait for the user, on a problem that a
document, a script or an error message already explains. Ask only for a decision that no
document answers. Report a blocker only after two different fixes failed, with their output.

## Ask, do not guess

When a decision blocks the work, stop and ask on the issue: the context in one sentence, the
options, your recommendation, and what each answer changes.

## Never

- Merge a PR.
- Deploy, write production data, send email, post to Slack or publish anything.
- Put a secret, a token or a `.env` value in code, logs, commits or messages.

## Report

End with `reports/<thread-code>.md` in the Captain's drive:

- Outcome in one sentence.
- Issue and PR links.
- What needs the user.
- What you verified, and where the evidence is.
- What you skipped, and why.
- One lesson for `references.md`, when there is one.

## Static detail or changed flow?

Before you capture evidence, ask: does this change a flow, or is it a static detail?

- **Static detail** (copy, layout, style, a new field or element): attach a before and an after screenshot of the same screen and data. Annotate the after image with the `annotated-screenshots` skill and mark the new element with a dashed outline (`"dashed": true` in `spec.json`).
- **Changed flow** (a new step, state or interaction): attach a recording of the whole path, and an annotated screenshot of the new element.
- **Bug**: attach the before and the after of the same steps and data. Mark the wrong element in the before image and the fixed element in the after image.
- The new or fixed element is the focus of the image. Crop to it plus some context, and never leave it unmarked.
