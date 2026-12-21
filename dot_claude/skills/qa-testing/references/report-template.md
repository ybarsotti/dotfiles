# Report conventions — session log, findings, severity, verdict

Everything the skill produces uses these three artifacts. Keep them in the working folder of the test round (one folder per feature/round, e.g. `qa/<feature>-<date>/`), evidence (screenshots) beside them.

## 1. Session log (fill DURING execution, never from memory)

One row per executed scenario — pass AND fail both get logged:

```markdown
| Scenario | Lens | Result | Data used | Evidence | Notes |
|---|---|---|---|---|---|
| Basic edit, dual-write | 1 | ✅ | order #1234 | before.png, after.png, systemB.png | Both systems consistent; auto-note created |
| Stale form vs cancel | 2 | ✅ | order #1235 (burned) | refusal.png | API refused: "Cannot update — order is cancelled" |
| Subscription orders get the button? | 3 | ❓ → Q1 | — | — | Not in the plan; asked the team |
```

Statuses: `✅ pass` · `❌ fail → B<n>` · `❓ question → Q<n>` · `💡 improvement → I<n>` · `⏭️ blocked/skipped (say what's missing)`.

**Finding IDs are typed:** `B<n>` = bug · `Q<n>` = question · `I<n>` = improvement. The ID prefix and the classification always match — no generic "F" IDs.

Also record at the top: build/version tested, env, the test-data policy agreed with the human (revert vs leave changed), and the **coverage matrix** for writes: one row per (system × expected side effect) with `access available? | evidence | gap` — systems you cannot reach are declared gaps, never inferred passes.

## 2. Findings

Every finding is a **concrete story** someone who didn't watch the test can understand alone. Format:

```markdown
### B1 — <one-line summary> · <Severity>        ← B=bug · Q=question · I=improvement
**What happened:** <who did what, in what order, what the system did — plain words, no jargon>
**Impact:** <what this costs in the real world — the wrong-package story, the lost sale, the confused agent>
**Should be:** <the expected behavior — every finding carries a direction, never just "it's wrong">
**Evidence:** <files / order numbers / timestamps>
```

Before filing a bug: check it against the plan's known-limitations list, and reproduce it once more if the environment changed since you saw it.

### Severity definitions (fixed — use these exact meanings)

| Severity | Meaning |
|---|---|
| **Critical** | Production down, data loss, security breach, money charged/shipped wrongly at scale |
| **High** | Major flow broken with no workaround, or silent data corruption risk (e.g., systems disagree and nobody is told) |
| **Medium** | Feature partially broken, workaround exists; or a real gap pending a design answer |
| **Low** | Cosmetic, minor UX, rare edge case |

## 3. The verdict — GO / NO-GO (the deliverable the team actually wants)

End every Mode-2 round with this, at the TOP of the report:

```markdown
## VERDICT: <choose EXACTLY ONE and delete the other: 🟢 FIT TO SHIP (GO) — or — 🔴 NOT FIT (NO-GO)>

<one paragraph: the strongest reason for the verdict>

### Blocking assessment
| Item | What it is | Blocks release? | Why |
|---|---|---|---|
| B1 … | bug + severity | Yes / No / No with caveat | one sentence |
| Q1 … | question | … | … |
| <untested area> | not executed + why | … | … |
```

Rules for the table:
- **Every** open finding, question, and untested area gets a row — nothing is silently omitted. An untested scenario with a reason ("no test data in staging") is honest coverage; an unmentioned one is a hole.
- "Blocks release?" is judged by: does shipping WITH this item risk money, data integrity, or the customer-facing promise of the feature? Platform issues that pre-exist the feature usually don't block it — say so explicitly.
- "No with caveat" must name the caveat (e.g., "verify X in prod smoke at release").
- The verdict is a **recommendation**: the human confirms it before it goes anywhere. And it is a *risk judgment*, never a proof — "testing can show the presence of bugs, but never their absence" (Dijkstra). A GO means "the remaining risk is acceptable and named", not "there are no bugs".

## 4. Sharing

Nothing leaves the session (Slack, PR comments, issues) without the human reviewing it first. When sharing a report with embedded images, remember relative image paths break outside the folder — either share the folder/zip or inline the images.
