#!/usr/bin/env bash
# shellcheck disable=SC2016,SC2034,SC1010 # checks are eval strings; "done" is a workflow.sh verb
# Checks workflow.sh and the workflow-gate.sh Stop hook.
# Run from the chezmoi source: bash dot_claude/skills/_shared/tests/executable_test-workflow-gate.sh
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC_SHARED="$(cd "$HERE/.." && pwd)"
SRC_HOOKS="$(cd "$HERE/../../../hooks" && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# Lay the files out as chezmoi applies them, without the executable_ prefix.
mkdir -p "$TMP/shared"
cp "$SRC_SHARED/executable_workflow.sh" "$TMP/shared/workflow.sh"
cp "$SRC_SHARED/executable_evidence-check.sh" "$TMP/shared/evidence-check.sh"
cp -R "$SRC_SHARED/workflows" "$TMP/shared/workflows"
cp "$SRC_HOOKS/executable_workflow-gate.sh" "$TMP/gate.sh"
chmod +x "$TMP/shared/workflow.sh" "$TMP/shared/evidence-check.sh" "$TMP/gate.sh"
W="$TMP/shared/workflow.sh"
export WORKFLOW_SH="$W" XDG_STATE_HOME="$TMP/state" WORKFLOW_TRUSTED_ROOT="$TMP"

pass=0 fail=0
ok() { if eval "$2"; then pass=$((pass + 1)); echo "ok: $1"; else fail=$((fail + 1)); echo "FAIL: $1"; fi; }

F="$TMP/test-runs/r1/chain.md"
OUT="$("$W" init "$F" simple-plan --project /p --plan /p/plan.md)"
ok "init prints the tracking line" '[[ "$OUT" == *"[workflow-gate] tracking $F"* ]]'
ok "init marks setup done" 'grep -q "^- \[x\] setup " "$F"'
ok "init includes the chain steps" 'grep -q "^- \[ \] review " "$F" && grep -q "^- \[ \] pr " "$F"'
ok "check fails while steps are open" '! "$W" check "$F" >/dev/null'

"$W" add "$F" build.1 "Task 1" --after build >/dev/null
"$W" add "$F" build.2 "Task 2" --after build >/dev/null
ok "add keeps the build rows in order after build" '[ "$(grep -o "^- \[ \] build[^ ]*" "$F" | cut -d" " -f4 | tr "\n" ,)" = "build,build.1,build.2," ]'

ok "done refuses a missing evidence path" '! "$W" done "$F" context /nope/missing 2>/dev/null'
"$W" done "$F" context "$F" >/dev/null
ok "done logs what is next" 'grep -q "done context: .*Next: pipeline" "$F"'
"$W" log "$F" "watch job abc" >/dev/null
ok "log adds a line to the Log" 'grep -q "watch job abc. Next:" "$F"'

"$W" add "$F" visual.home "qa-ui on home" --after build >/dev/null
ok "a visual step refuses a sentence as evidence" '! "$W" done "$F" visual.home "codex read the canvas files" 2>/dev/null'
mkdir -p "$TMP/shots"; ok "a visual step refuses a folder with no image" '! "$W" done "$F" visual.home "$TMP/shots" 2>/dev/null'
printf x > "$TMP/shots/home-1440.png"
ok "a visual step accepts a folder of screenshots" '"$W" done "$F" visual.home "$TMP/shots" >/dev/null'

ok "review can be skipped before any build" '"$W" skip "$F" review "plan only" >/dev/null'
"$W" todo "$F" review >/dev/null
"$W" done "$F" build.1 "pytest: 3 passed" >/dev/null
ok "review cannot be skipped after a build step is done" '! "$W" skip "$F" review "no time" 2>/dev/null'
ok "close refuses to skip review after a build" '! "$W" close "$F" "stop" 2>/dev/null'

G="$TMP/test-runs/r2/chain.md"; "$W" init "$G" simple-plan >/dev/null; "$W" close "$G" "plan only" >/dev/null
"$W" reopen "$G" "plan only" >/dev/null
ok "reopen opens again the steps that close skipped" 'grep -q "^- \[ \] build " "$G" && grep -q "^- \[ \] review " "$G" && grep -q "^- \[x\] setup " "$G"'

"$W" wait "$F" build.2 "worker w1" >/dev/null
ok "check passes while a step waits" '"$W" check "$F" >/dev/null'
"$W" todo "$F" build.2 >/dev/null

# The hook: a transcript that ran init is gated; one that did not is left alone.
T1="$TMP/t1.jsonl"; T2="$TMP/t2.jsonl"
jq -nc --arg o "[workflow-gate] tracking $F" '{type:"user",message:{content:[{type:"tool_result",content:$o}]}}' >"$T1"
jq -nc '{type:"user",message:{content:"hello"}}' >"$T2"
hook() { jq -nc --arg t "$1" --argjson a "${2:-false}" '{transcript_path:$t, stop_hook_active:$a}' | "$TMP/gate.sh" >/dev/null 2>&1; }
ok "hook blocks a tracked session with open steps" '! hook "$T1"'
ok "hook leaves an untracked session alone" 'hook "$T2"'
ok "hook honours stop_hook_active" 'hook "$T1" true'
SUB="$(jq -nc --arg t "$T2" --arg a "$T1" '{transcript_path:$t, agent_transcript_path:$a}')"
ok "hook reads the subagent transcript on SubagentStop" '! (printf "%s" "$SUB" | "$TMP/gate.sh" >/dev/null 2>&1)'

cp "$T1" "$TMP/t3.jsonl"
jq -nc '{type:"user",message:{content:"ok, encerrar mesmo assim"}}' >>"$TMP/t3.jsonl"
ok "hook stands aside after the escape phrase" 'hook "$TMP/t3.jsonl"'

# A tracking line that names a file outside a run folder is ignored.
mkdir -p "$TMP/elsewhere"; cp "$F" "$TMP/elsewhere/chain.md"
T4="$TMP/t4.jsonl"
jq -nc --arg o "[workflow-gate] tracking $TMP/elsewhere/chain.md" '{type:"user",message:{content:[{type:"tool_result",content:$o}]}}' >"$T4"
ok "hook ignores a step file outside a run folder" 'hook "$T4"'

"$W" close "$F" "test" 2>/dev/null || true
"$W" done "$F" review "/deep-review: 0 HIGH" >/dev/null
"$W" close "$F" "user waived proof: test" >/dev/null
ok "hook lets a finished workflow stop" 'hook "$T1"'

# The proof step: each Evidence map id needs a passing proof at HEAD.
R="$TMP/repo"; mkdir -p "$R"; git -C "$R" init -q; git -C "$R" -c user.email=t@t -c user.name=t commit -q --allow-empty -m init; printf 'plan.md\n' >"$R/.git/info/exclude"
SHA="$(git -C "$R" rev-parse --short HEAD)"
printf '# Plan\n\n## Evidence map\n| id | covers | proof | proof kind |\n|---|---|---|---|\n| R-001 | a | `test -d .` | command |\n| <rule id> | x | y | z |\n| EC-001 | b | `t2` | qa |\n\n## QA\n| id | x |\n' >"$R/plan.md"
P="$TMP/test-runs/r3/chain.md"; "$W" init "$P" implement --project "$R" --plan "$R/plan.md" >/dev/null
E="$TMP/test-runs/r3/evidence.tsv"; EC="$TMP/shared/evidence-check.sh"
: >"$E"
ok "evidence check fails on a missing id" '! "$EC" "$R/plan.md" "$E" --repo "$R" >/dev/null'
ok "proof step refuses a missing id" '! "$W" done "$P" proof "$E" 2>/dev/null'
ok "evidence check writes the result of a command proof that it ran" 'grep -q "^R-001	a	test -d .	pass	$SHA" "$E"'
printf 'EC-001\tb\tt2\tfail\t%s\n' "$SHA" >>"$E"
ok "evidence check fails on a failed proof" '! "$EC" "$R/plan.md" "$E" --repo "$R" >/dev/null'
printf 'EC-001\tb\tt2\tpass\tdeadbee\n' >"$E"
ok "evidence check fails on a proof at an old SHA" '! "$EC" "$R/plan.md" "$E" --repo "$R" >/dev/null'
printf 'EC-001\tb\tt2\tpass\t%s\nR-999\tz\tt\tpass\t%s\n' "$SHA" "$SHA" >"$E"
ok "evidence check fails on an id not in the map" '! "$EC" "$R/plan.md" "$E" --repo "$R" >/dev/null'
printf 'EC-001\tb\tt2\tdeferred by user: "ship without it"\t%s\n' "$SHA" >"$E"
ok "evidence check passes with every id proved or deferred" '"$EC" "$R/plan.md" "$E" --repo "$R" >/dev/null'
ok "proof step accepts a passing evidence file" '"$W" done "$P" proof "$E" >/dev/null 2>&1'

# The agent cannot claim a pass: the script runs the proof and believes its exit code.
R2="$TMP/repo2"; mkdir -p "$R2"; git -C "$R2" init -q; git -C "$R2" -c user.email=t@t -c user.name=t commit -q --allow-empty -m init; printf 'plan.md\n' >"$R2/.git/info/exclude"
S2="$(git -C "$R2" rev-parse --short HEAD)"; E2="$TMP/test-runs/r10/evidence.tsv"; mkdir -p "$(dirname "$E2")"
printf '## Evidence map\n| id | covers | proof | proof kind |\n|---|---|---|---|\n| R-001 | a | `false` | command |\n' >"$R2/plan.md"
printf 'R-001\ta\tfalse\tpass\t%s\n' "$S2" >"$E2"
ok "evidence check fails a command proof that fails, when the file says pass" '! "$EC" "$R2/plan.md" "$E2" --repo "$R2" >/dev/null && grep -q "R-001.*fail: exit 1" "$E2" && [ -s "$(dirname "$E2")/proofs/R-001.log" ]'
STUB="$TMP/test-local"; printf '#!/bin/sh\necho "$@" >>"%s/stub.args"\n' "$TMP" >"$STUB"; chmod +x "$STUB"
printf '## Evidence map\n| id | covers | proof | proof kind |\n|---|---|---|---|\n| R-001 | a | `pytest tests/test_a.py::test_b` | test |\n| R-002 | b | `tests/test_c.py::test_d` | test |\n| R-003 | c | `just e2e` | test |\n' >"$R2/plan.md"
: >"$E2"
TEST_LOCAL="$STUB" "$EC" "$R2/plan.md" "$E2" --repo "$R2" >/dev/null 2>&1
ok "a test proof runs through test-local" 'grep -qx "pytest tests/test_a.py::test_b" "$TMP/stub.args" && grep -qx "pytest tests/test_c.py::test_d" "$TMP/stub.args"'
ok "a test proof that is not a test command is not run" 'grep -q "^R-003.*not run" "$E2"'
printf 'x\n' >"$R2/dirty.py"
ok "evidence check refuses a dirty working tree" '! TEST_LOCAL="$STUB" "$EC" "$R2/plan.md" "$E2" --repo "$R2" 2>&1 | grep -q pass'
rm "$R2/dirty.py"
printf 'a\n' >"$R2/f.py"; git -C "$R2" add f.py; git -C "$R2" -c user.email=t@t -c user.name=t commit -qm f; git -C "$R2" update-index --skip-worktree f.py; printf 'b\n' >"$R2/f.py"
ok "evidence check refuses a skip-worktree file that hides an edit" '! "$EC" "$R2/plan.md" "$E2" --repo "$R2" >/dev/null 2>&1'
git -C "$R2" update-index --no-skip-worktree f.py; git -C "$R2" checkout -q f.py
printf '## Evidence map\n| id | covers | proof | proof kind |\n|---|---|---|---|\n| ../x | a | `test -d .` | command |\n' >"$R2/plan.md"
ok "evidence check refuses an id that is not like R-001" '! "$EC" "$R2/plan.md" "$E2" --repo "$R2" >/dev/null 2>&1 && [ ! -e "$(dirname "$E2")/x.log" ]'

Q="$TMP/test-runs/r4/chain.md"; "$W" init "$Q" quick --plan "$R/plan.md" >/dev/null
ok "quick flow has review and proof but no QA agents" 'grep -q "^- \[ \] proof " "$Q" && grep -q "^- \[ \] review " "$Q" && ! grep -q "qa-business" "$Q"'

H="$TMP/test-runs/r5/chain.md"; "$W" init "$H" quick --plan "$R/plan.md" >/dev/null
for s in setup acceptance scope build review proof; do "$W" done "$H" "$s" "t" >/dev/null 2>&1 || "$W" skip "$H" "$s" "user waived $s: t" >/dev/null 2>&1; done
ok "last done step names the final message to the user" '"$W" done "$H" pr "https://x" 2>/dev/null | grep -q "final message to the user"'

U="$TMP/ui"; mkdir -p "$U"; git -C "$U" init -q -b main; git -C "$U" -c user.email=t@t -c user.name=t commit -q --allow-empty -m base
git -C "$U" update-ref refs/remotes/origin/main HEAD; mkdir -p "$U/src"; echo x >"$U/src/Card.tsx"
git -C "$U" add -A; git -C "$U" -c user.email=t@t -c user.name=t commit -q -m ui
V="$TMP/test-runs/r6/chain.md"; "$W" init "$V" implement --project "$U" >/dev/null; "$W" done "$V" build "abc" >/dev/null 2>&1
ok "qa-ui cannot be skipped when the branch changes a UI file" '! "$W" skip "$V" qa-ui "user reply: no need mobile QA" 2>/dev/null'
ok "qa-ui skip works with the user waiver of qa-ui" '"$W" skip "$V" qa-ui "user waived qa-ui: \"skip qa-ui\"" >/dev/null 2>&1'

X="$TMP/test-runs/r7/chain.md"; "$W" init "$X" simple-plan --project "$U" >/dev/null
"$W" done "$X" ui "canvas" >/dev/null 2>&1
ok "screens cannot be skipped after the ui step" '! "$W" skip "$X" screens "plan approved" 2>/dev/null'
ok "screens needs the user approval quote" '! "$W" done "$X" screens "looks good" 2>/dev/null && "$W" done "$X" screens "user approved: \"pode seguir\"" >/dev/null 2>&1'
mkdir -p "$TMP/.claude/x-runs/r6"; cp "$V" "$TMP/.claude/x-runs/r6/chain.md"; printf 'rule\n' >"$TMP/.claude/x-runs/r6/constraints.md"
ok "init lists constraints of earlier runs of the project" 'HOME="$TMP" "$W" init "$TMP/test-runs/r8/chain.md" implement --project "$U" 2>/dev/null | grep "r6/constraints.md" >/dev/null'

A="$TMP/test-runs/r9/chain.md"; "$W" init "$A" quick --project "$R" --plan "$R/plan.md" >/dev/null
ok "acceptance needs acceptance.md" '! "$W" done "$A" acceptance "user approved: \"ok\"" 2>/dev/null'
printf '## Requirements\nR-001 a\n## Edge cases\nEC-001 b Cover now\nEC-009 c Out of scope\nBR-002 rule\n' >"$TMP/test-runs/r9/acceptance.md"
ok "acceptance refuses the agent's own approval" '! "$W" done "$A" acceptance "criteria look complete" 2>/dev/null'
ok "acceptance cannot be skipped without the user waiver" '! "$W" skip "$A" acceptance "simple change" 2>/dev/null'
ok "acceptance accepts the user approval" '"$W" done "$A" acceptance "user approved: \"pode\"" >/dev/null 2>&1'
printf 'R-001\ta\tt1\tpass\t%s\nEC-001\tb\tt2\tpass\t%s\n' "$SHA" "$SHA" >"$TMP/test-runs/r9/evidence.tsv"
ok "proof refuses a map that leaves out an accepted id" '! "$W" done "$A" proof "$TMP/test-runs/r9/evidence.tsv" 2>"$TMP/p.err" && grep -q BR-002 "$TMP/p.err"'

P="$TMP/test-runs/r10/chain.md"; "$W" init "$P" quick --plan "$R/plan.md" >/dev/null; "$W" done "$P" build "abc" >/dev/null 2>&1
ok "proof cannot be skipped after a build step is done" '! "$W" skip "$P" proof "no tests here" 2>/dev/null'
ok "close refuses to skip proof after a build without the user waiver" '"$W" done "$P" review "r" >/dev/null 2>&1; ! "$W" close "$P" "stop" 2>/dev/null'
ok "proof skip works with the user waiver of proof" '"$W" skip "$P" proof "user waived proof: \"sem prova\"" >/dev/null 2>&1'

# hotfix: the red step needs a test that fails on the defect.
H="$TMP/test-runs/h1/chain.md"
"$W" init "$H" hotfix --project /p --plan /p/plan.md >/dev/null
ok "hotfix flow has the red step" 'grep -q "^- \[ \] red " "$H"'
printf 'FAILED test_refund - assert 0 == 1\nexit=0\n' > "$TMP/pass.log"
ok "red refuses a test that passed" '! "$W" done "$H" red "$TMP/pass.log" 2>/dev/null'
printf 'collected 0 items\nexit=5\n' > "$TMP/none.log"
ok "red refuses a run with no test" '! "$W" done "$H" red "$TMP/none.log" 2>/dev/null'
printf "ImportError: cannot import name 'x'\nexit=1\n" > "$TMP/load.log"
ok "red refuses a test that fails to load" '! "$W" done "$H" red "$TMP/load.log" 2>/dev/null'
printf 'FAILED test_refund - assert 0 == 1\nexit=1\n' > "$TMP/red.log"
ok "red accepts a test that fails on the defect" '"$W" done "$H" red "$TMP/red.log" >/dev/null 2>&1 && grep -q "^- \[x\] red " "$H"'

# Bug 3: a hotfix has a fix row, not a build row. Review and proof stay unskippable after it.
H2="$TMP/test-runs/h2/chain.md"
"$W" init "$H2" hotfix --project /p --plan /p/plan.md >/dev/null
ok "hotfix: review can be skipped before the fix" '"$W" skip "$H2" review "plan only" >/dev/null && "$W" todo "$H2" review >/dev/null'
"$W" done "$H2" fix "abc123" >/dev/null
ok "hotfix: review cannot be skipped after fix is done" '! "$W" skip "$H2" review "no time" 2>/dev/null'
ok "hotfix: proof cannot be skipped after fix is done" '! "$W" skip "$H2" proof "no time" 2>/dev/null'

# The implementer flows use tdd-red (a command and its result), not the global red handler.
for flow in implementer-backend implementer-frontend; do
  I="$TMP/test-runs/i-$flow/chain.md"
  "$W" init "$I" "$flow" >/dev/null
  ok "$flow has a tdd-red step and no red step" 'grep -q "^- \[ \] tdd-red " "$I" && ! grep -q "^- \[.\] red " "$I"'
  ok "$flow: tdd-red accepts a command and its result" '"$W" done "$I" tdd-red "pytest tests/test_a.py: 2 failed, exit=1" >/dev/null 2>&1'
done

# Bug 1: "plan" writes or replaces the Plan line, so proof works after a plan skill ran init without --plan.
N="$TMP/test-runs/n1/chain.md"
"$W" init "$N" simple-plan --project "$R" >/dev/null
ok "no Plan line before the plan subcommand" '! grep -q "^Plan: " "$N"'
ok "proof refuses a run with no Plan line" '! "$W" done "$N" proof "$E" 2>/dev/null'
"$W" plan "$N" "$R/plan.md" >/dev/null
ok "plan writes the Plan line after Project" '[ "$(grep -c "^Plan: " "$N")" = 1 ] && grep -qx "Plan: $R/plan.md" "$N" && [ "$(sed -n 4p "$N")" = "Plan: $R/plan.md" ]'
"$W" plan "$N" "$R/plan.md" >/dev/null
ok "plan is idempotent" '[ "$(grep -c "^Plan: " "$N")" = 1 ]'
"$W" plan "$N" "$R/other.md" >/dev/null
ok "plan replaces an earlier Plan line" '[ "$(grep -c "^Plan: " "$N")" = 1 ] && grep -qx "Plan: $R/other.md" "$N"'
"$W" plan "$N" "$R/plan.md" >/dev/null
ok "proof passes once the plan subcommand ran" '"$W" done "$N" proof "$E" >/dev/null 2>&1'
ok "plan keeps the steps intact" 'grep -q "^- \[x\] proof " "$N" && grep -q "^## Steps" "$N"'

echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
