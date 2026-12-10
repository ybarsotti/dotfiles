import { definePlugin } from "@capy/plugin-sdk";
import { existsSync, readdirSync, readFileSync, statSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";

// Runs the Claude Code hooks of this computer in Capy threads. Each hook gets the payload
// that Claude Code would send, and its answer is mapped back to Capy:
//   exit 2 or permissionDecision "deny"/"ask"  -> block
//   updatedInput                               -> input rewrite
//   additionalContext                          -> context
// Capy ignores ~/.claude/settings.json, so this file is the list of hooks that apply.
const HOME = homedir();
const CLAUDE = join(HOME, ".claude");
const HOOKS = join(CLAUDE, "hooks");
const WORKFLOW = join(CLAUDE, "skills/_shared/workflow.sh");
const PATH = `/opt/homebrew/bin:${HOME}/.local/bin:/usr/local/bin:/usr/bin:/bin`;
const STEP_FILE_MAX_AGE_MS = 2 * 24 * 3600 * 1000;

type Cmd = { file: string; args?: string[] };
const hook = (name: string): Cmd => ({ file: join(HOOKS, name) });

// poll-guard stays out: it points to Claude Code tools (Monitor, run_in_background) that Capy lacks.
const BASH_GUARDS = [
  "push-guard.sh",
  "stdin-guard.sh",
  "mermaid-guard.sh",
].map(hook);
const BASH_CONTEXT = [hook("gitnexus-hook.sh"), hook("graphify-nudge.sh")];
const EDIT_GUARDS = [hook("plan-path-guard.sh")];
const AFTER_EDIT = [hook("layer-check.sh"), hook("auto-format.sh")];
const PROMPT = [
  { file: join(HOME, ".local/bin/prompt-router"), args: ["hook"] },
  hook("run-budget.sh"),
];
const SESSION = [hook("codeintel-context.sh")];

const RULES = [
  "Capy's own orchestration comes first: Captain and crew messages, plan mode, request_decision (Needs you), issues and Capy's pull request tool. The rules below add to it.",
  "Read ~/.claude/skills/_shared/capy.md before you run a skill from ~/.claude/skills.",
  "When you run such a skill, carry the task to a ready-for-review PR with green CI. Stop at the gates that Capy or the skill names. Do not end a turn only to report progress.",
].join("\n");

type Answer = {
  block?: string;
  input?: Record<string, unknown>;
  context?: string;
};

async function runClaude(ctx: any, cmd: Cmd, payload: object): Promise<Answer> {
  if (cmd.file.startsWith("/") && !existsSync(cmd.file)) return {};
  const res = await ctx.exec(cmd.file, cmd.args ?? [], {
    input: JSON.stringify({
      cwd: ctx.repoDir,
      session_id: ctx.threadCode,
      ...payload,
    }),
    env: { ...process.env, PATH, CLAUDE_PROJECT_DIR: ctx.repoDir },
    timeoutMs: 25_000,
  });
  if (res.exitCode === 2)
    return { block: res.stderr.trim() || "Blocked by a Claude Code hook." };
  let out: any;
  try {
    out = JSON.parse(res.stdout);
  } catch {
    return {};
  }
  const h = out?.hookSpecificOutput ?? {};
  const reason = h.permissionDecisionReason ?? out?.reason ?? "";
  if (h.permissionDecision === "deny" || out?.decision === "block")
    return { block: reason };
  if (h.permissionDecision === "ask")
    return { block: `Ask the user first: ${reason}` };
  return { input: h.updatedInput, context: h.additionalContext };
}

// Runs hooks in order. The first block wins. Input rewrites chain into the next hook.
async function chain(
  ctx: any,
  cmds: Cmd[],
  payload: { tool_input?: any; [key: string]: unknown },
): Promise<Answer> {
  const notes: string[] = [];
  let input: Record<string, unknown> | undefined;
  for (const cmd of cmds) {
    const p = input
      ? { ...payload, tool_input: { ...payload.tool_input, ...input } }
      : payload;
    const a = await runClaude(ctx, cmd, p);
    if (a.block) return { block: a.block };
    if (a.input) input = { ...input, ...a.input };
    if (a.context) notes.push(a.context);
  }
  return { input, context: notes.join("\n\n") || undefined };
}

function editedFiles(event: any): string[] {
  return event.tool === "apply_patch"
    ? (event.input.filePaths ?? [])
    : [event.input.filePath];
}

// Capy gives no transcript, so the step file of a thread is the newest chain.md whose
// "Project:" line is the thread's repository. Each Capy thread has its own worktree.
function stepFileFor(repoDir: string): string | undefined {
  let best: { path: string; mtime: number } | undefined;
  for (const root of readdirSync(CLAUDE).filter((d) => d.endsWith("-runs"))) {
    for (const run of readdirSync(join(CLAUDE, root))) {
      const path = join(CLAUDE, root, run, "chain.md");
      if (!existsSync(path)) continue;
      const mtime = statSync(path).mtimeMs;
      if (
        Date.now() - mtime > STEP_FILE_MAX_AGE_MS ||
        (best && mtime <= best.mtime)
      )
        continue;
      const head = readFileSync(path, "utf8").slice(0, 2000);
      if (
        head.startsWith("# Workflow: ") &&
        /^Project: (.+)$/m.exec(head)?.[1]?.trim() === repoDir
      )
        best = { path, mtime };
    }
  }
  return best?.path;
}

export default definePlugin({
  name: "claude-hooks",
  hooks: {
    sessionStart: {
      id: "rules-and-code-intel",
      description:
        "Add the work-to-PR rules and the code-intelligence context of the repository",
      async run(event, ctx) {
        const a = await chain(ctx, SESSION, {
          hook_event_name: "SessionStart",
          source: event.source,
        });
        return { context: [RULES, a.context].filter(Boolean).join("\n\n") };
      },
    },
    userPrompt: {
      id: "prompt-router",
      description: "Name the skill that fits the message, and the run budget",
      async run(event, ctx) {
        const a = await chain(ctx, PROMPT, {
          hook_event_name: "UserPromptSubmit",
          prompt: event.text,
        });
        return { context: a.context };
      },
    },
    beforeTool: [
      {
        id: "bash-guards",
        description:
          "Push guard, stdin guard, Mermaid guard, then code context",
        match: ["bash"],
        timeoutSeconds: 120,
        async run(event, ctx) {
          const payload = {
            hook_event_name: "PreToolUse",
            tool_name: "Bash",
            tool_input: event.input,
          };
          const a = await chain(
            ctx,
            [...BASH_GUARDS, ...BASH_CONTEXT],
            payload,
          );
          return a.block
            ? { block: a.block }
            : { input: a.input, context: a.context };
        },
      },
      {
        id: "plan-path-guard",
        description: "Refuse a plan file that skipped its Plannotator gate",
        match: ["edit", "write", "apply_patch"],
        async run(event, ctx) {
          for (const file_path of editedFiles(event)) {
            const tool_name = event.tool === "write" ? "Write" : "Edit";
            const a = await chain(ctx, EDIT_GUARDS, {
              hook_event_name: "PreToolUse",
              tool_name,
              tool_input: { file_path },
            });
            if (a.block) return { block: a.block };
          }
        },
      },
    ],
    afterTool: {
      id: "layer-check-and-format",
      description: "Report layer-rule errors in the edited file, and format it",
      match: ["edit", "write", "apply_patch"],
      timeoutSeconds: 60,
      async run(event, ctx) {
        if (event.isError) return;
        const notes: string[] = [];
        for (const file_path of editedFiles(event)) {
          const tool_name = event.tool === "write" ? "Write" : "Edit";
          const a = await chain(ctx, AFTER_EDIT, {
            hook_event_name: "PostToolUse",
            tool_name,
            tool_input: { file_path },
          });
          const note = a.block ?? a.context;
          if (note) notes.push(note);
        }
        if (notes.length) return { context: notes.join("\n\n") };
      },
    },
    stop: {
      id: "workflow-gate",
      description:
        "Send the agent back to work while its step file has an open step",
      async run(event, ctx) {
        // Messages to the Captain or another agent are Capy coordination: never hold them.
        // Block once per turn, so Capy's own retry cap is never reached.
        if (event.reason === "message_agent" || event.attempt > 1) return;
        if (!existsSync(WORKFLOW)) return;
        const file = stepFileFor(ctx.repoDir);
        if (!file) return;
        if ((await ctx.exec(WORKFLOW, ["check", file])).exitCode === 0) return;
        const status = await ctx.exec(WORKFLOW, ["status", file]);
        return {
          block: [
            `[workflow-gate] ${file} has open steps.`,
            status.stdout.trim(),
            `Do the next step now. When it is done, run: workflow.sh done "${file}" <id> <evidence>.`,
            "Skip a step that does not apply, with the reason. Mark a step wait or block when you wait for a job or ask the user.",
            `If the user stopped the run, run: workflow.sh close "${file}" "<reason>".`,
          ].join("\n"),
        };
      },
    },
  },
});
