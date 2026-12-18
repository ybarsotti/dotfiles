# Review benchmark: one reviewer or a panel

Status: designed, not run. Run it when the Claude and Codex quota allows.

## Question

Does the `default` panel (ten personas) find more real defects than the `single` variant (one reviewer that reads the same persona files)? Is the extra cost worth it?

## Evidence so far

- One controlled study (arXiv 2611.23283) found that a single agent matches or beats a multi-agent design on review, at lower cost. Its tables are mixed.
- A deployed four-agent system at Ericsson rated 96% of 206 findings correct. It has no single-agent control.
- No study compares personas with one reviewer that has a good prompt.

## Setup

1. Pick 8 merged PRs from repositories that you know. Each PR must have a defect that a later commit or incident fixed. Include 2 PRs with a UI change and 2 with a migration.
2. For each PR, write the list of known defects before any run. A defect is `file:line` plus one sentence. This list is the ground truth.
3. For each PR, check out the commit before the fix, with the PR diff as the scope.

## Runs

For each PR, run both variants on the same scope and the same day:

```bash
S=~/.claude/skills/deep-review/scripts/dispatch.sh
$S single  --scope <base>...<head> --keep-artifacts
$S default --scope <base>...<head> --keep-artifacts
```

Do not run the fix phase. Use `--no-fix`. Each run writes `report.md` and `findings.jsonl` under `~/.claude/deep-review-runs/<RUN_ID>/`.

## Measure

Fill one row per PR and variant.

| PR | Variant | Known defects found | Known defects total | Findings that are false positives | Findings that are real but not on the list | Wall time | Tokens or cost |
|----|---------|---------------------|---------------------|-----------------------------------|--------------------------------------------|-----------|----------------|

Judge a finding by reading the code, not the severity. Count a real extra finding as a true positive and add it to the list.

## Decision rule

- `single` finds at least 90% of the defects that the panel finds, and costs at most half: keep `single` as the default and run the panel only for large or risky changes.
- The panel finds more than 10% extra real defects: restore the panel as default. Keep `single` for small changes.
- In between: run the panel for security, migration and permission changes only.

Record the result and the date in this file. To restore the panel as default, set `VARIANT="default"` in `scripts/dispatch.sh` and revert the `SKILL.md` line.
