# Delegate mode — the user is away until the report

In delegate mode the run goes from the request to a PR with green CI and a report, with no stop
for the user. The user reads the report when they come back. This file overrides every "ask",
"wait" and "stop" of the skills that point here, except the hard stops below.

## Start

Delegate mode is the default for every run of the skills that point here. The user's words:
"diria que pode até ser padrão ne, que aí dps eu so ajusto as coisas".

The mode is off only when the user's message asks for that, for example "interativo",
"interactive", "espera por mim", "me pergunta antes", "wait for me", or the `--interactive`
argument. Then every skill asks and waits as it describes. Each time it waits for the user,
send a `PushNotification` with the question in one line. The user is often away.

1. Write `$RUN_DIR/delegate.md` with the time and the words that started the mode, or `default`.
2. Append `delegate mode` to `constraints.md`. Put them in every agent and worker brief.
3. When the user is still in the chat, ask nothing more. Start the run.

The mode runs every step of the skill. It does not skip a step. It answers for the user at
each point where the skill asks or waits.

## Each point where a skill asks or waits

Take the recommended option. Record it in `decisions.md` as
`D-n delegated: <decision> — options: <list> — reason: <reason>`. Then continue.

- **A question with a recommendation** (the pipeline, the planner, the grill, stages, the
  `/hotfix` question): the recommendation is the answer. With no recommendation, choose with
  the order of `inbox.md`, "Decisions during a build chain".
- **The `/hotfix` QA choice:** there are no user words to quote. Record the skip of `qa` as
  `delegated: <recommended option>`, never as `user chose no QA: <words>`. The recommendation
  is qa-business for a billing, order or permission fix.
- **Acceptance approval:** mark `acceptance` done with
  `user approved: delegated "<the user's words>"`.
- **The canvas:** do not wait for the user's look. The `qa-ui` parity check still runs.
- **The Plannotator gate:** render the plan page and record its path. Pass the gate for the
  user as `deep-plan` describes ("When the user delegated the approval"). Mark `gate` done
  with `delegated: <plan page path>`.
- **Option C:** never. Ultracode needs the user's typed word. Run option B.
- **A round limit with failures left:** fix what is safe. List the rest in the report and in
  the PR body under `## Open`. Open the PR as a draft when a blocking finding is left.
- **The watch** (`ship-it/references/watch.md`, steps 4 and 6): take the least-impact
  choice and record it. A conflict in logic that another PR changed: stop the watch for that
  PR and list it.
- **The Lynceus human review** (`after-approval.md`, section 7 step 6): it moves after the
  PR. Write `Lynceus deferred: delegate mode` in `decisions.md`. `/ship-it` accepts that line.
  When CI is green, open the review with `lynceus:review` on the PR head and leave it open for
  the user. Its `decisions.md` holds one row per `delegated` decision: `Decision`, `Rejected
  alternative`, and in `Reason` the reason and how to reverse it. The user comments on a
  decision there to reverse it. A `request-changes` goes through the chain as usual: fix,
  review, push, CI, and a new Lynceus review.

The user reviews the delegated decisions in Lynceus, not one by one in the Inbox. Never hold
the run for an answer.

## Time budget and new gates

A delegated run can stall when each review round adds one more proof to collect. These rules
stop that:

- **Time budget.** Each task gets 2 hours 30 minutes from `build_started` in `$RUN_DIR/timing.md` to an
  open PR. When the
  budget ends, open the PR with the evidence that exists. List each missing proof under
  `## Open` in the PR body and in the report. Use a draft only when a CRITICAL or HIGH
  finding is still open.
- **A new risk is an open item, not a gate.** A reviewer or QA round can find a new risk
  after the plan, such as a race, query cost on a replica, or parity with an old report.
  Record it under `## Open`. Fix it before the PR only when it is CRITICAL or HIGH and the
  fix fits in the budget.
- **"No mock" covers the system under test.** When the user asks for tests without mocks, run
  the code, the API, the authentication and the database for real. A third-party service
  that the isolated environment cannot reach (a payment provider, a carrier, a partner API)
  may run in its test mode or behind the repository's own mock of its HTTP boundary. Name
  each simulated boundary in the evidence.
- **The loop does not wait on itself.** When the same blocker shows up in two checks in a
  row, apply the rule above that fits it. Do not check it a third time.
- **Three tries per gate.** A gate (a test, a review finding, a QA check) gets 3 fix attempts
  for the same cause. After the third failure, stop fixing it. Record it under `## Open` with
  the 3 attempts and the premise they shared. Continue with the rest of the run.
- **The builder does not move the finish line.** A worker or a fixer never deletes, skips or
  loosens a test, an assertion or an acceptance criterion to make a gate pass. A gate that
  passes only after such a change counts as failed. The plan's acceptance criteria change
  only through a decision in `decisions.md`, made by this session, not by the worker.
- **The builder never judges its own work.** The review and the QA of a change run in an agent
  that did not write it.

## Hard stops

Delegate mode never does these. Each one goes to `## Waiting for you` in the report, and
the run continues with the rest:

- merge a PR, deploy, release or tag;
- write to a production system or production data;
- force-push, delete a branch, or delete data that is not a test fixture;
- send a message to a person: Slack, email, or a Jira comment that is not a status move of
  `jira-workflow`;
- spend money, rotate or create a secret, or change a permission or an account.

When a hard stop blocks every remaining step, finish the report and stop.

## End — the report the user reads

The run ends when one of these is true: the PR is open with CI green, or nothing more can
go on without the user.

1. Update `$RUN_DIR/report.md` after the active watch ends, not before. It starts with:
   - `## Status`: the PR link, draft or ready, the CI state at the last check, the head SHA.
   - `## Waiting for you`: each hard stop, each open item, and the Lynceus link.
   - `## Decisions taken for you`: each `delegated` row of `decisions.md`, with how to
     reverse it.
   Then the usual report sections (`after-approval.md`, section 8).
2. Send one Inbox message, or a `PushNotification`, with the report path and the PR link.
3. Keep the long watch running, as `watch.md` describes.
