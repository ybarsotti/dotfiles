# Formal test-design techniques — apply when the requirement's shape calls for them

These four classic black-box techniques (Myers, *The Art of Software Testing*, 1979; formalized in the ISTQB syllabus) turn requirements into *systematic* scenario sets instead of guessed ones. In MODE 1, scan every requirement for these shapes; when one matches, derive the scenarios with the technique and say which technique you used. Don't force them — a requirement with no ranges, states or rule combinations doesn't need them.

## 1. Equivalence Partitioning (EP) — "inputs the system treats the same way form one class"

**Shape that triggers it:** an input with a domain (amounts, quantities, text lengths, types of user/order).
**How:** split the domain into partitions the system should treat identically — valid and invalid ones. Test ONE representative per partition instead of dozens of random values.
**Micro-example:** "transfer limit is $10,000" → partitions: valid (0 < x ≤ 10,000), invalid-above (> 10,000), invalid-zero/negative (≤ 0), invalid-non-numeric. Four scenarios cover what forty random values wouldn't.

## 2. Boundary Value Analysis (BVA) — "bugs live at the edges"

**Shape:** any partition from Equivalence Partitioning with numeric or ordered boundaries.
**How:** test exactly at each boundary and immediately on each side of it. Myers: *"test cases that explore boundary conditions have a higher payoff than cases that do not."*
**Micro-example:** limit $10,000 → test 9,999.99 · 10,000.00 · 10,000.01. Also: empty string vs 1 char vs max vs max+1; zero items; the last allowed date.

## 3. Decision Table — "combinations of conditions → outcomes"

**Shape:** a business rule with 2+ interacting conditions ("if the customer is X AND the order is Y, then…"). This is where combinatorial bugs hide — each condition tested alone passes, a combination fails.
**How:** columns = every combination of condition values; rows = conditions then expected outcomes. Every column is a scenario; impossible columns are declared impossible (that's information too).
**Micro-example:** editable address? Conditions: order status (processing/shipped/cancelled) × channel (website/marketplace/excluded-channel) × item state (none shipped / some shipped). The table forces the cell nobody wrote down: "processing order, excluded channel" — offered or blocked?

## 4. State Transition — "the entity has a lifecycle"

**Shape:** any entity with statuses (order: placed→paid→processing→shipped→delivered / cancelled / refunded).
**How:** draw the states and allowed transitions; derive scenarios for (a) every VALID transition, (b) every INVALID transition attempt (the interesting half — the guard rails), (c) the action-under-test in EVERY state, not just the two the plan mentions.
**Micro-example:** "edit address" × order lifecycle → a matrix with one cell per state. Cells the handoff didn't mention (partially-shipped? refund-in-progress? just-created-not-yet-imported?) are exactly where the real defects were found.

## How this composes with the lenses

These techniques live mostly inside **Lens 1** (turning stated requirements into complete scenario sets) and sharpen **Lens 2** (boundaries and unstated table cells are where things break). They do not replace **Lens 3** — exploration finds the requirements nobody wrote; the techniques exhaust the ones somebody did. Dijkstra's warning applies to both: *"program testing can be used to show the presence of bugs, but never to show their absence"* — a complete decision table is still not proof, only better-aimed effort.
