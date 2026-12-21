# deep-review

Multi-agent peer review skill. The default is `auto`: the full panel for a large or risky diff, one reviewer for a small diff and for the re-check of a fix. The `single` variant starts one Codex reviewer that reads every persona file in one prompt. The `default` variant starts ten reviewer personas (Claude and Codex, headless). Both write one consolidated report.

## Quick start

```bash
# 1. Make sure you're in a git repo with a diff vs main
cd ~/your-project

# 2. Run the slash command from Claude Code
/deep-review                              # auto: panel for a large or risky diff, else 1 reviewer
/deep-review default                      # the full panel: 10 personas, each once
/deep-review --dry-run                    # preview the plan without spending tokens

# 3. Pick a different lens
/deep-review security-focused             # security lenses
/deep-review adversarial-debate           # 5 dimensions × approver-vs-rejecter pairs

# 4. Review a specific PR or file
/deep-review --scope PR-1234              # GitHub PR (uses `gh pr diff`)
/deep-review --scope file:src/auth.ts     # single file vs main
/deep-review --scope feature-x..feature-y # arbitrary git range
```

Reports are saved to `~/.claude/deep-review-runs/<RUN_ID>/report.md`.

## Architecture

```
slash command (~/.claude/commands/deep-review.md)
   │
   ▼
SKILL.md (this skill — orchestrates)
   │
   ▼
scripts/dispatch.sh  — parses args, builds run dir, fans out, aggregates
   ├── scripts/collect-context.sh  — git diff + repo metadata + linked Jira/Linear task
   ├── scripts/reviewer.sh         — runs ONE reviewer (claude -p OR codex exec)
   └── scripts/aggregate.sh        — builds report.md; `claude -p` only for variants that do not record findings
```

All reviewers run **headless in background** (no Orca terminals, no UI clutter). Claude-side reviewers run on **Sonnet**; the Codex side runs on Codex. Each reviewer's prompt is a **fixed file** at `personas/<id>.md` — the orchestrator never writes reviewer prompts; the dispatcher loads the file and appends the variant's role/focus + output schema. A variant with `record_findings: true` (`single` and `default`) has each reviewer append findings with `scripts/record.sh`. `report.sh` then builds `report.md` from `findings.jsonl`. This step makes no aggregator call. After the report, the skill runs a `/simplify` cleanup pass on the reviewed scope.

## Variants

| Variant | When to use |
|---------|-------------|
| `auto` (the default) | `scripts/pick-variant.sh` picks `default` when the diff has 300 changed lines or more, 10 files or more, or a risky path, and `single` otherwise. A run with `--prior` (the re-check of a fix) is always `single`. Basis: one run of each on one real PR gave 20 real problems (1 serious) for the panel against 4 (none serious) for one reviewer, at 15.3M against 3.7M tokens. That is a signal, not proof |
| `single` | One Codex reviewer. It reads the persona files of `default` as sections of one prompt (`bundle: default`) and leaves out a persona whose `only_when_changed` matches no changed file. Its persona id is `single`. It covers every lens, but a run of it is not ten separate results |
| `default` | The full panel. General PR review with 10 fixed lenses, each run once — `security`, `senior-backend` (data flow, schema and query performance, observability), `senior-frontend` (component quality, accessibility, responsiveness, design fidelity), `ui-ux` (project UI patterns, usability, componentization, motion), `correctness` (edge cases, concurrency, test coverage), `architecture` (structure and type precision), `simplicity` (over-engineering and reinvention), `project-fit` (repo rules, docs, layout and naming, task scope), `shortcut-watchdog` (work claimed against work done), `test-quality` (needed, well built, right boundary; only when test files change) |
| `stage-light` | A `light` stage of a staged feature (`_shared/stages.md`): `senior-frontend`, `ui-ux`, `simplicity`, `shortcut-watchdog` |
| `security-focused` | Anything touching auth, payments, secrets, or external input |
| `adversarial-debate` | When you want strong arguments both ways before merging a contentious change |
| `stress-test` | Paranoid mode — 10 personas simulating concrete failure scenarios (races, partial failures, network chaos, time bugs, abuse, etc). Use before shipping anything fragile. |

Variant files are plain YAML at `~/.claude/skills/deep-review/variants/*.yml`. Add your own — the dispatcher picks them up automatically by filename.

## Writing a custom variant

```yaml
name: my-variant
description: One-line description shown in --dry-run output
output_schema: |
  ```yaml
  verdict: APPROVE | REQUEST_CHANGES | REJECT
  findings:
    - severity: CRITICAL | HIGH | MEDIUM | LOW
      file: ...
      line: ...
      title: ...
      description: ...
      suggestion: ...
  notes: ...
  ```
personas:
  - id: my-persona              # kebab-case, becomes filename
    role: One-line role         # shown in report
    focus: |
      What this persona looks for. Free text.
    runner: any                  # `claude` | `codex` | `any` (default — assigned by --ratio)
    requires_mcp: ["linear"]     # optional — skipped if not available
    prompt: |
      System-prompt text. Be specific about scope.
      Tell the persona what to ignore (other reviewers handle it).
```

## Cost guardrails

The `single` variant runs one reviewer on Codex and keeps Claude quota free. `auto` uses it for small diffs and re-checks.

The `default` variant runs 10 reviewers, each persona once. Each one uses roughly **3-8k input + 1-3k output tokens**. It makes no aggregator call. Codex runs security, architecture, correctness, senior-backend and shortcut-watchdog. Claude runs the other five.

Use `--dry-run` to preview the plan and the estimated cost before you pay. `--reviewers` and `--ratio` change the run only for personas with `runner: any`. A persona run twice duplicates its findings, so use them with care.

The Claude side runs on Sonnet; the Codex side runs `gpt-6.2-sol` with `model_reasoning_effort=medium` (ignores the `~/.codex/config.toml` default, so review depth doesn't drift with your interactive config). Override per run:

```bash
DEEP_REVIEW_CODEX_MODEL=gpt-6.1-sol DEEP_REVIEW_CODEX_EFFORT=high /deep-review
```

Valid efforts: `none|minimal|low|medium|high|xhigh|max`. xhigh costs more tokens and time per Codex reviewer — drop to `high` for quick passes.

## Linked task awareness

The `scope-completeness` persona compares the diff to a Jira/Linear task. Auto-detected from:
1. Branch name (e.g. `feat/PROJ-123-x`)
2. Recent commit messages (any `[A-Z]+-[0-9]+` token)
3. Override with `--task PROJ-123`

When the task is found, `collect-context.sh` tries `lineark issue view <id>` to fetch the body. If not available, the task ID is still passed but the persona notes the gap.

## Security signals

`collect-context.sh` calls `security-signals.sh`, which runs the installed local scanners on the
changed files and the diff: gitleaks, semgrep, gosec, govulncheck, osv-scanner, checkov (or
`trivy config` without it), zizmor, kube-linter and, with a `policy/` folder, conftest. Their
output goes into `context.md` under `## Security signals`. The `security` persona must confirm
each hit as a finding or refute it in its `scanners` checklist note. An applicable scanner that
is not installed is listed as a coverage gap. A pull request scope runs only gitleaks, on the diff.

## Test signals and the ub-mode gates

Each reviewer prompt tells the reviewer to judge the change against the `ub-mode` skill.
`collect-context.sh` calls `test-signals.sh`, which writes `## Test signals` into `context.md`:

- `crapper` on the changed source files. It runs with `--no-coverage` by default, so it
  reports the cyclomatic complexity. `DEEP_REVIEW_RUN_TEST_SIGNALS=1` runs the tests for the
  CRAP score.
- `dryer --threshold 0.8` on the whole tree, cut to the pairs that touch a changed file.
- The `mutate` and `test-overlap` just recipes, when the repository defines them.

The `simplicity` persona reads the dryer pairs. The `test-quality` persona reads the rest. A
pull request scope runs none of them.

## Cross-tool

This skill lives in `~/.claude/commands/` so it's invoked from Claude. The reviewers themselves run as background subprocesses — `single` uses `codex exec`, and `default` splits its personas between `claude -p` and `codex exec`. Switching the orchestrator from Claude to Codex needs an equivalent command file under Codex's prompts directory (not yet built — phase 2).

## Troubleshooting

| Symptom | Likely cause | Fix |
|---------|--------------|-----|
| `yq not installed` | First run on a fresh machine | `brew install yq` (or `chezmoi apply` once the package list is synced) |
| `no timeout binary` | macOS without coreutils | `brew install coreutils`; the skill falls back to a perl one-liner if neither is present |
| Reviewers all return "failed" | claude/codex CLIs not authenticated | Run `claude` and `codex` interactively once to log in |
| Empty diff error | Branch is identical to base | Pass `--scope` with a real range |
| codex hangs | Sandbox prompt waiting on TTY | The skill uses `--dangerously-bypass-approvals-and-sandbox` — if this still happens, check for stale interactive sessions |

## File layout

```
~/.claude/skills/deep-review/
├── README.md                         # this file
├── SKILL.md                          # protocol Claude reads when /deep-review runs
├── scripts/
│   ├── dispatch.sh                   # main orchestrator
│   ├── collect-context.sh            # builds context.md
│   ├── security-signals.sh           # local scanner output for context.md
│   ├── test-signals.sh               # crapper, dryer and test recipe output for context.md
│   ├── reviewer.sh                   # runs ONE reviewer
│   └── aggregate.sh                  # consolidates results
└── variants/
    ├── single.yml                    # 1 reviewer, bundles the persona files of default (the default variant)
    ├── default.yml                   # 10 personas, the full panel
    ├── stage-light.yml               # 4 personas, light stage of a staged feature
    ├── security-focused.yml          # 10 personas, security lens
    └── adversarial-debate.yml        # 5 approver-vs-rejecter pairs
```

Reports persist at `~/.claude/deep-review-runs/<RUN_ID>/report.md` (the run dir at `/tmp/deep-review/...` is cleaned up unless `--keep-artifacts`).
