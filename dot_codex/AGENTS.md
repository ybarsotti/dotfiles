# Global AGENTS.md

@RTK.md

# Code Intelligence

Use the MCP servers in `~/.codex/config.toml` before a workaround: `serena` (symbols and references; it activates the project of the current folder), `gitnexus` (blast radius), `context7` (library docs), `obscura` (local pages), `atlassian`, `slack`, `logfire`.
Run GitNexus impact on a function that other files call before you change it. If the index is stale, run `gitnexus analyze --index-only`. If `graphify-out/GRAPH_REPORT.md` exists, read it before broad architecture questions.

# Building Code

- Write code, identifiers, comments, docs and commit messages in English.
- When you write production code as a worker of the build chain, read `~/.claude/skills/_shared/implementer-rules.md`. Before UI code, read `~/.claude/skills/_shared/ui-quality.md`.
- Start a mockup or screen layout from the real screens: read their code and components. Do not draw it from memory.
- CI runs full suites, end-to-end runs and whole-project checks. Push the branch and read the result with `gh pr checks`. Run a full suite locally only when the user asks.
- Run focused tests through `~/.local/bin/test-local` from the package directory. It queues for up to 9 minutes, so give the Bash call a timeout of 600000 ms. Exit 75 means the queue stayed full: do other work and retry once later. Do not bypass it and do not use watch mode.
- Implementation, fixes, QA and review run on `gpt-6.1-terra`. Plans, designs and brainstorming run on `gpt-6.2-sol`. Pass `-m gpt-6.1-terra` when you start another Codex agent for code.
- Open a pull request only with `/ship-it`. A hook (`push-guard.sh`) blocks a docs-only push while CI runs and a migration that conflicts with the base.
- Push once per round: commit the code, then the evidence, then push both. Each push restarts CI.
- Before a push that adds a migration, rebase on the PR base. If the base added a migration in the same folder, regenerate yours on top of it.
- Choose the browser by target. `kitesurf` MCP for a public page. `obscura` MCP for `localhost` or a private address. A real browser only for the user's logged-in profile or QA video.
- Use the `cf` CLI for Cloudflare unless the project has a Wrangler config.
- Run `caveman` in full mode in chat. `stop caveman` or `normal mode` turns it off.

# Writing Style — Simplified Technical English

Anything you write that outlives the conversation follows **ASD-STE100** (Simplified
Technical English): docs, code comments, commit messages, PR and issue text, plans,
reports, and memory files. Write complete sentences with articles. This prose is not chat.

## Rules
- One instruction per sentence. Procedural sentences hold 20 words or fewer, descriptive ones 25.
- Paragraphs hold 6 sentences or fewer, and cover one topic each.
- Use the active voice and the present tense. Write "the script reads the manifest", not "the manifest is read".
- One word carries one meaning. Choose a term and reuse it. A lane stays a lane; never rename it for variety.
- Keep noun clusters to 3 words. Write "the script that validates run state", not "the run state validation script".
- State technical facts plainly. Do not use idiom, metaphor, or slang for them.
- Write sequential actions as separate sentences or numbered steps. Do not chain them into one sentence.
- Say what to do. Prefer the positive instruction when it carries the same rule as the negative one.

## Length
- Give the answer first. Add the support after it. Do not write a preamble and do not restate the question.
- Do not summarise work that the diff or the tool output already shows.
- Delete a sentence that only signals effort, such as "I carefully reviewed every file".

## Precedence
- **Chat replies**: `caveman` wins while it is active. Fragments and dropped articles are its purpose. STE governs the persisted artifacts that caveman already exempts.
- **Code**: `ponytail` decides what gets built. STE shapes only the prose around it.
- **Never compress away** a negation, a number, a unit, an exact error string, or a safety warning. Brevity never outranks accuracy.

# User Instructions and Reports

- When the user limits the scope, or names a tool, a name or an approach, append their exact
  words to `constraints.md` in the run folder (`$RUN_DIR`), or to the scratchpad when no run
  exists. Read the file again before each phase. Put its full text in every agent or worker
  brief. A constraint holds until the user changes it.
- Run every step of a skill. Skip a planning or review step (grill, plan review, a review
  round, blindspot, Plannotator, code review, QA) only when the user's message names that
  step. Quote that message in the skip reason. A waiver covers only what it names: "no need
  mobile QA" drops the 390 px check, not the `qa-ui` agent.
- When you summarize a handoff, a ticket or a document, list each item you drop or defer,
  with the reason.
- Mark each fact about an external system as READ, with its source, or INFERRED. Never state
  an INFERRED fact as a fact.
- Each question to the user stands alone. The user does not keep a list, so an id or a label
  without its text means nothing to them. Never write "I am still waiting on X, Y and Z".
  For each open question, give the context in one sentence, the options, your recommendation
  and what each answer changes. Ask again with the full text each time.
- Ask only what blocks the work. When a question has a safe default, take it. Record it in
  `decisions.md` in the run folder, and tell the user in one line that they can reverse it.
- Keep each open question in `open-questions.md` in the run folder. Remove it when the user
  answers it or when the work no longer needs it. Re-read the file before you ask again.
- When a run ends, and each time the user asks about a run's PRs, status or result, answer
  from the run folder. Give the run report link and its path first. Then state what was
  needed, the result, what the user can expect next, and the evidence for each requirement.
  A list of PRs and CI states alone is not an answer.

## Review guidelines

These rules apply to every Codex code review of a pull request: `/review`, `codex review`, an
automatic review, and a review that a skill starts.

- Report only P0 and P1 findings. A P2, a P3 or a nit is not a finding. List it at most once,
  as a one-line follow-up under the summary, and do not post it as an inline comment.
- Review only the commits after the last review. Find the newest `Reviewed through: <sha>`
  line in the pull request comments, or read `$RUN_DIR/last-reviewed-sha`. Review
  `<sha>..HEAD`. With no earlier review, review the whole diff.
- End each review with `Reviewed through: <head sha>`.
- Do not repeat a finding that a thread already answered, fixed or declined.
- After 3 review rounds on one pull request, report only P0 findings.
