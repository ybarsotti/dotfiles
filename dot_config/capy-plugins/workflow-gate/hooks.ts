import { definePlugin } from "@capy/plugin-sdk";
import { existsSync, readdirSync, readFileSync, statSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";

// Port of ~/.claude/hooks/workflow-gate.sh. Capy gives no transcript, so the step file of a
// thread is the newest chain.md whose "Project:" line is the thread's repository. Each Capy
// thread has its own worktree, so the match is per thread.
const HOME = homedir();
const CLAUDE = join(HOME, ".claude");
const WORKFLOW = join(CLAUDE, "skills/_shared/workflow.sh");
const MAX_AGE_MS = 2 * 24 * 3600 * 1000;

function stepFileFor(repoDir: string): string | undefined {
  let best: { path: string; mtime: number } | undefined;
  for (const root of readdirSync(CLAUDE).filter((d) => d.endsWith("-runs"))) {
    const rootPath = join(CLAUDE, root);
    for (const run of readdirSync(rootPath)) {
      const path = join(rootPath, run, "chain.md");
      if (!existsSync(path)) continue;
      const mtime = statSync(path).mtimeMs;
      if (Date.now() - mtime > MAX_AGE_MS || (best && mtime <= best.mtime)) continue;
      const head = readFileSync(path, "utf8").slice(0, 2000);
      const project = /^Project: (.+)$/m.exec(head)?.[1]?.trim();
      if (head.startsWith("# Workflow: ") && project === repoDir) best = { path, mtime };
    }
  }
  return best?.path;
}

export default definePlugin({
  name: "workflow-gate",
  hooks: {
    sessionStart: () => ({
      context: [
        "Read ~/.claude/skills/_shared/capy.md before you run a skill from ~/.claude/skills.",
        "Carry a task to an open, non-draft PR with green CI in one run.",
        "End a turn only at a gate that the skill names (acceptance, plan approval, screens) or for a question that blocks the work. Mark that step `wait` or `block` with workflow.sh first.",
        "Never end a turn to report progress or to ask whether to continue. A push and the PR of the task are part of the task, not publishing.",
      ].join("\n"),
    }),
    stop: {
      id: "open-workflow-steps",
      description: "Send the agent back to work while its step file has an open step",
      timeoutSeconds: 30,
      async run(_event, ctx) {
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
