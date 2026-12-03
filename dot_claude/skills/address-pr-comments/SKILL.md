---
name: address-pr-comments
description: Use when a PR review requests changes, a new actionable comment arrives during the PR watch, or the user asks to address, answer or resolve PR comments. Fixes only valid in-scope comments, replies in each thread, reruns tests. Not for a first review.
---

# Address PR comments

A review comment is a claim, not an order. Verify it against the code before you change
anything. Fix what is valid and inside the PR's scope. Answer every thread with the fix or the
reason for no fix.

The request to run this skill includes the replies and the thread resolutions on the PR. Do
them without asking again, unless the user limits the task to analysis or a draft. This skill
gives no permission to merge, deploy or open new issues.

## 1. Establish the boundary

1. Read the PR title and body, the linked task, and the approved plan when one exists.
2. State the PR's intended outcome and its exclusions in two lines.
3. Fetch the review threads with their ids and their resolved state. A flat comment list does
   not show resolution. Use GraphQL:
   ```bash
   gh api graphql -F owner=<owner> -F repo=<repo> -F n=<n> -f query='
     query($owner:String!,$repo:String!,$n:Int!){repository(owner:$owner,name:$repo){
       pullRequest(number:$n){reviewThreads(first:100){nodes{id isResolved isOutdated
         comments(first:20){nodes{databaseId author{login} path line body}}}}}}}'
   ```
4. Read the review bodies and the top-level comments too: `gh pr view <n> --json reviews,comments`.
5. Skip the threads that are already resolved, and the ids the caller already handled.

## 2. Triage every comment

Read the current code, its callers and the requirement before you decide. Merge duplicate
comments that report one cause.

| Disposition | Action |
| --- | --- |
| Valid and in scope | Make the smallest complete fix, including the callers it affects, and a test that fails without it. |
| Already fixed or outdated | Confirm it on the current head. Cite the line or the commit. |
| Invalid | Give the concrete counter-evidence. Leave the code unchanged. |
| Valid but out of scope | Record it as a follow-up for the user. Keep it out of this PR. |
| Needs a product decision | Ask the user. Continue the work that does not depend on it. |

A comment is valid when it names a concrete failure: wrong behaviour, a security or data
integrity defect, a missed requirement, or a broken written repository rule. A severity label
or a reviewer's insistence does not make a comment valid.

**Show every finding to the user.** Before a fix list goes to a fixer, show the user one table
with every finding of every reviewer, nits included: id, severity, one-line problem, your
recommendation (fix or skip) and the reason. Never drop a finding from the table because of
its severity. The user decides what a skip covers. A finding left out of the table is a lost
finding.

**Fix only P0 and P1.** A comment tagged P2 or P3, MEDIUM or LOW, or a nit is not fixed in
this PR. Reply that it is recorded as a follow-up, add it to `## Open` in the PR body, and
resolve the thread. Fix it only when the user asks. Each fix of a P2 started one more review
round that found the next P2.

**3 review rounds per PR at most.** Count each round of fixes and push in
`$RUN_DIR/review-rounds`. After round 3, fix nothing more from reviews except a P0. Reply
to each new comment with the follow-up disposition, and tell the user.

**Only the delta after the first review round.** The first review of the PR covers the whole
diff. After it, a new comment on lines that did not change since that review is a late
finding. Fix it in this PR only when it names a CRITICAL or HIGH defect: data loss, security,
money, or a broken requirement. Otherwise record it as a follow-up for the user and reply so.
Each extra round costs a push and a full CI run.

**No scope creep.** An optional abstraction, an unrelated cleanup, a cosmetic change or a
speculative guard is not a reason to grow the PR. When a valid fix cannot fit the PR's
intended outcome, tell the user. Do not expand the scope in silence.

## 3. Fix and verify

1. Apply each accepted fix. Follow the existing architecture and conventions.
2. Read the resulting diff. Remove anything the fix did not need.
3. Rerun the tests that cover the changed code, then the checks the repository requires.
4. A pending, skipped or absent check is not a passing check.
5. Do not weaken a test, a lint rule or a threshold to close a comment.
6. Fix every accepted comment of the round first, then push once. Wait until each reviewer
   that the push starts has posted before the next round. One push per round, not one per
   comment: each push starts the full CI again.
7. Commit and push through the repository's normal route. When a pre-push hook refuses the
   push, fix what it reports, commit, and push again. The hook runs the checks that CI would
   fail on.

## 4. Reply and resolve

Reply only after the fix is on the remote head and the tests pass.

1. Reply in each thread with the disposition, the fix commit SHA or the line, and the
   verification:
   ```bash
   gh api repos/<owner>/<repo>/pulls/<n>/comments/<comment-id>/replies -f body='<reply>'
   ```
2. Resolve each thread you fixed, and each thread you declined with evidence:
   ```bash
   gh api graphql -F id=<thread-id> -f query='
     mutation($id:ID!){resolveReviewThread(input:{threadId:$id}){thread{isResolved}}}'
   ```
3. Leave a thread open when the defect remains or the decision waits on the user.
4. Fetch the threads again. Verify that every addressed thread shows `isResolved: true`.
5. When a permission error blocks a resolution, report the exact error. Do not claim the
   thread is closed.

## 5. Report

Give the user one line per comment: the link, the disposition, and the commit or the reason.
Then list the follow-ups, the questions that wait on the user, the test results, and the
threads still open.
