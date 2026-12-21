# Testability check — is this spec/plan even testable as written?

Run this BEFORE deriving scenarios (Plan mode, step 0). A requirement that fails these checks produces vague tests that catch nothing — the cheapest fix is rewriting the requirement, not writing more tests. Grade each requirement, then the spec as a whole.

## The six dimensions (adapted for specs/plans)

For each requirement, ask:

1. **Understandability — is "correct" defined?**
   Can two people read this and expect the same behavior? Red flags: "should work properly", "handles errors gracefully", "fast", "user-friendly" — adjectives without observable meaning.
   *Fix: ask for the concrete expected outcome ("shows message X", "responds in < N seconds").*

2. **Observability — can the outcome be seen from outside?**
   Where does the effect appear: a screen, a record, a message, a file? If the requirement's effect is invisible (internal state only), it cannot be verified as written.
   *Fix: ask where the result should be observable — that answer usually improves the design too.*

3. **Controllability — can the preconditions be set up?**
   Does testing this need data, states or events we can create on demand (an order in status X, a customer with subscription Y, a specific date)? If a precondition cannot be produced in a test env, say what is missing.
   *Fix: request test data/seeding, a simulation path, or a config toggle.*

4. **Completeness — are the states, limits and combinations enumerated?**
   This is where the formal techniques bite: an input range with no stated limits, a lifecycle with unstated statuses, a rule with unlisted condition combinations = requirements with holes. The decision table / state matrix will EXPOSE the missing cells — list them as questions.
   *Fix: enumerate with the author ("what are ALL the statuses where this applies?").*

5. **Stability — does the expected behavior depend on something volatile?**
   Third-party responses, current time/date, another team's system mid-migration. Tests against volatile ground give flaky verdicts.
   *Fix: pin the dependency (fixed test data, simulated clock) or declare the volatility in the report.*

6. **Isolation (decomposability) — can this be tested on its own?**
   If verifying requirement A always drags in B, C and a full end-to-end setup, failures won't point anywhere. Note which requirements can only be tested together — that coupling is information for the developer too.

## Grading

Per requirement: `✅ testable` · `⚠️ testable with clarification` (say which dimension and what question resolves it) · `❌ not testable as written` (say why and propose the rewrite).

Spec verdict (top of the Plan-mode output): one short paragraph — overall quality, the count per grade, and the top gaps. A spec with many ⚠️/❌ deserves a conversation with its author BEFORE test execution is planned; say so explicitly.

**Why this matters:** an untestable requirement is a defect in the requirement — found at the cheapest possible moment. Every ❌ caught here is a bug that never gets written.
