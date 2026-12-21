# The four lenses — and the charter playbook

Testing is not one activity. It is (at least) four different questions asked about the same feature. A dev's default instruction — "test if it works" — covers only the first. Run them **one lens at a time**; each lens has its own mindset and its own kind of result.

## Where the lenses come from (theoretical grounding)

These are not inventions of this skill — they are the classic schools of software testing:
- **Glenford Myers** (*The Art of Software Testing*, 1979): *"Testing is the process of executing a program with the intent of finding errors."* → Lens 2. Myers also fathered the formal techniques in `test-design-techniques.md`.
- **James Bach & Michael Bolton** (*Testing and Checking Refined*, Rapid Software Testing): **checking** = applying algorithmic decision rules to observations (automatable — Lens 1 alone is checking); **testing** = *"evaluating a product by learning about it through exploration and experimentation — questioning, study, modeling, observation, inference."* → why Lens 1 alone is never enough.
- **Cem Kaner** (coined *exploratory testing*, 1984): learning, test design, execution and interpretation as parallel, mutually supportive activities — the tester's freedom AND responsibility. → Lens 3.
- **Elisabeth Hendrickson** (*Explore It!*): exploration guided by **charters** — vary interactions, sequences, configurations; decide what "expected" means when exercising the software in unexpected ways. → the charter format used throughout this skill.
- **Jerry Weinberg / Cem Kaner**: *"quality is value to some person"* — testing judges value, not only correctness. → Lens 4.
- **Edsger W. Dijkstra** (*Notes on Structured Programming*, 1970): *"Program testing can be used to show the presence of bugs, but never to show their absence."* → why the coverage matrix declares gaps instead of inferring passes, and why the final verdict is a risk judgment, not a proof.

---

## Lens 1 — Answer the requirements ("does it do what the plan says?")

Confirmation testing / "checking". Take every explicit claim in the plan/handoff and verify it. Two rules make this stronger than the default:
- **Every ✅ in the handoff is an unverified claim.** "Already tested locally", "the AI verified it", "works on my machine" — all of it gets re-executed. (Real case: a handoff's 7 scenarios were "AI-tested locally"; re-running them in staging found the main flow broken.)
- Checking is automatable; don't stop here. This lens confirms presence of correctness, never absence of defects.

**Typical result:** pass/fail per requirement.

## Lens 2 — Hunt defects ("where does it break?")

The classic school: the tester's job is to break the system before the customer does. Attack patterns that pay off most often:

| Pattern | The question | Real example that paid |
|---|---|---|
| **Dual-write disagreement** | The action writes to 2+ systems — what if one saves and the other doesn't? Is the user told? | Site saved the new address, fulfillment system silently didn't → shipping label printed with the OLD address while the agent saw "success". |
| **Format-valid, semantically wrong** | Inputs that pass every format check but are internally inconsistent. | "Atlanta, GA" with a New Jersey ZIP — sailed through validation and exposed the divergence above. |
| **The stale form** | Open a form; make the world change (another tab edits, order gets cancelled); save the old form. | Save on a just-cancelled order must be refused by the API, not just by a disabled button. |
| **Double-submit** | Click Save twice fast. One write or two? One audit note or two? | |
| **Guards via API, not UI** | A disabled button is not a guard. Can the action still be fired with the form already open / via request replay? | |
| **Status-transition matrix** | Enumerate states (paid/processing/shipped/cancelled/refunded…) × the action. Test every cell, not just the two in the plan. | Refunded and shipped orders correctly refused; the matrix is how you know you covered all of them. |
| **Boundary moments** | Just-created, just-cancelled, mid-deploy, first-ever use. | An order edited seconds after checkout — before the fulfillment system imported it — hit an intentional-but-dangerous "write to one system only" path. |

**Typical result:** bugs with reproduction stories.

## Lens 3 — Explore and discover ("what exists here that nobody wrote down?")

The highest-value lens. The plan describes the feature the author imagined; the system contains much more. Use it with curiosity, pull loose threads, and ask about everything the document is silent on:

- **Adjacent entities:** the plan covers "orders" — what about *subscription* orders? Imported orders? Orders from other sales channels? (Real case: "do subscription orders get the edit button?" was not in the handoff — asking it surfaced a genuine design question.)
- **Other entry points:** the same action often exists in two screens (main page vs. embedded panel). Test BOTH — embedded variants lag behind. (Real case: a ticket-panel showed a stale status badge the main page didn't.)
- **Excluded scopes:** if the plan says "X is out of scope", verify X is actually *prevented*, not merely unmentioned.
- **Reference data completeness:** dropdowns and enums — do they cover the real world? (Real case: the US state list had Puerto Rico but no military APO/FPO codes — customers with those addresses would be uneditable.)
- **What breaks the tester breaks the user:** if YOU can't figure out which build is deployed, or can't reach an order right after purchase, a support agent can't either — that's a finding, not an inconvenience.

**Typical result:** questions for the team and discovered gaps — often more valuable than bugs.

## Lens 4 — Use it like a human ("is this good for the person using it?")

Put on the actual user's skin — usually a non-technical person in a hurry (a support agent mid-call, a warehouse operator). Judge, don't just verify:

- **Error messages:** would this message help that person? Raw technical text ("SupplyBuy 403", stack traces, HTTP codes) shown to an end user is always a finding.
- **Stale UI:** errors that linger after being fixed, badges/headers that don't refresh, counters that lie for a while.
- **Recoverability:** after a failure, does the person know what happened and what to do next?
- **Effort:** how many clicks/fields for the common case? Is required data pre-filled?

Findings from this lens are usually *improvements*, and they must carry a recommendation — never report "this is bad" without "**should be:** …".

**Typical result:** improvement suggestions with concrete "should be" directions.

---

## The two disciplines (under all four lenses)

1. **Enumerate-then-verify every side effect of every write, in every system.**
   Before acting, list what the action is supposed to touch: primary record, second system's record, auto-notes, audit/history, list headers and badges, downstream artifacts (labels, emails, background jobs). After acting, check each one. *The success message is not on the list — it is the thing being audited.*

2. **Trust nothing that wasn't verified in this session.**
   Dev said it works → verify. Another AI said it passed → verify. It worked this morning → the build may have changed; verify. When the environment shifts under you (mid-rollout, hot deploys), pause and flag it — findings taken during a shifting environment are void until re-confirmed.

## Choosing depth

Not every feature deserves every charter. Scale by blast radius: money, customer data, and anything that prints/ships/charges get the full matrix; an internal read-only screen may only need lenses 1 and 4. When in doubt, ask: *"what is the most expensive mistake this feature could make?"* — and aim lens 2 and 3 at that.
