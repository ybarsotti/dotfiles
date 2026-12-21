---
name: "QA Testing"
description: "Test like a QA — not just 'does it work?'. Four testing lenses (verify requirements, hunt defects, explore the unwritten, judge as a real user) + formal test-design techniques, packaged for any developer's test loop. Plan mode grades the spec's testability and generates scenarios from it; Execute mode runs them against a live env and delivers a GO/NO-GO release verdict."
tags:
  - qa
  - testing
  - exploratory-testing
  - test-design
  - staging
  - release-validation
type: private
origin: internal
version: "1.1.0"
author: "Adriano Saadeh"
---

# QA Testing

Born from a real case: two AIs tested the same feature — one with database, logs and cloud access reported all green; the other, with only a browser and this skill's instructions, found a silent dual-write divergence that printed shipping labels with the wrong address. The difference was not tooling — it was the questions asked.

**What it does:** turns "test this feature" into four lenses — verify the requirements (with formal techniques: equivalence partitioning, boundary value analysis, decision tables, state transitions), hunt defects (races, dual-writes, semantically-wrong inputs), explore what nobody wrote down, and judge the feature as its real user. Every write is verified in every system it touches; every finding tells a concrete story with a severity and a "should be"; every round ends with a GO/NO-GO verdict and a "blocks release?" table.

**Two moments to use it:**
- **Plan mode** — right after your plan/spec is refined: generates the test scenarios + the QA questions your plan can't answer (no running app needed).
- **Execute mode** — in your test loop against staging/ephemeral: runs the lenses, logs evidence, delivers the verdict.

**Grounding:** Myers (*The Art of Software Testing*), Bach & Bolton (testing vs checking), Kaner (exploratory testing), Hendrickson (*Explore It!* charters), Dijkstra. Self-contained — no external files or other skills required.
