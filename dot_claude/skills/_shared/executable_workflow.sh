#!/usr/bin/env bash
# workflow.sh — the step file of a workflow run.
#
# The orchestrator and every spawned agent keep one step file. Each step is one row. The
# Stop hook `workflow-gate.sh` reads the file and blocks the end of a turn while a step is
# still open. Only a session that ran `init` is tracked: `init` prints the tracking line that
# the hook looks for in the transcript.
#
# Usage:
#   workflow.sh init   <file> <flow> [--project DIR] [--plan PATH]
#   workflow.sh plan   <file> <plan-path>         write or replace the "Plan:" line (proof needs it)
#   workflow.sh add    <file> <id> <title> [--after <id>]
#   workflow.sh done   <file> <id> <evidence>      evidence: an existing path, a URL or a command
#                                                  proof: the evidence.tsv path; it must pass evidence-check.sh
#   workflow.sh skip   <file> <id> <reason>
#   workflow.sh wait   <file> <id> <what>          an Orca worker or a background job
#   workflow.sh block  <file> <id> <question>      a question to the user
#   workflow.sh todo   <file> <id>                 open the step again
#   workflow.sh close  <file> <reason>             skip every open step (the user stopped the run)
#   workflow.sh log    <file> <text>               add a line to the Log (a correction, a job id)
#   workflow.sh reopen <file> <reason>             open again every step that close skipped with <reason>
#   workflow.sh status <file>                      what is done, what is next, what is left
#   workflow.sh check  <file>                      exit 0 when no step is open, else exit 1
#
# Row format:  - [x] <id> | <title> | <detail>
#   [ ] todo   [x] done   [-] skipped   [~] waiting   [!] blocked
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FLOWS="${WORKFLOW_FLOWS_DIR:-$HERE/workflows}"
# A step in this list cannot be skipped once a build or fix step is done. The final deep review
# always runs over code that was built.
NOSKIP="review"

die() { printf 'workflow.sh: %s\n' "$*" >&2; exit 2; }
now() { date -u +%Y-%m-%dT%H:%M:%SZ; }
abspath() { case "$1" in /*) printf '%s' "$1" ;; *) printf '%s/%s' "$PWD" "$1" ;; esac; }

# Print "<mark> <id> <title> <detail>" for each row, tab-separated.
rows() {
  awk -F' \\| ' '/^- \[.\] / {
    mark = substr($1, 4, 1); id = substr($1, 7)
    printf "%s\t%s\t%s\t%s\n", mark, id, $2, $3
  }' "$1"
}

has_row() { rows "$1" | awk -F'\t' -v id="$2" '$2 == id { found = 1 } END { exit !found }'; }

next_open() { rows "$1" | awk -F'\t' '$1 == " " { print $2 " — " $3; exit }'; }

left_count() { rows "$1" | awk -F'\t' '$1 == " " || $1 == "~" || $1 == "!" { n++ } END { print n + 0 }'; }

any_build_done() { rows "$1" | awk -F'\t' '$1 == "x" && $2 ~ /^(build|fix)/ { f = 1 } END { exit !f }'; }

log_line() {
  local file="$1" text="$2" next
  next="$(next_open "$file")"
  printf -- '- %s %s. Next: %s. Left: %s.\n' "$(now)" "$text" "${next:-none}" "$(left_count "$file")" >>"$file"
}

# Rewrite the row of <id> with a new mark and detail.
set_row() {
  local file="$1" id="$2" mark="$3" detail="$4" tmp
  has_row "$file" "$id" || die "no step '$id' in $file"
  tmp="$(mktemp)"
  MARK="$mark" ID="$id" DETAIL="$detail" awk -F' \\| ' '
    /^- \[.\] / && substr($1, 7) == ENVIRON["ID"] {
      printf "- [%s] %s | %s | %s\n", ENVIRON["MARK"], ENVIRON["ID"], $2, ENVIRON["DETAIL"]; next
    }
    { print }' "$file" >"$tmp"
  mv "$tmp" "$file"
}

# Print the UI files that the branch changes against its base: screens, components, styles.
ui_files() {
  local project base ref
  project="$(sed -n 's/^Project: //p' "$1" | head -1)"
  [ -d "${project:-}" ] || return 0
  for ref in origin/HEAD origin/main origin/master; do
    base="$(git -C "$project" merge-base HEAD "$ref" 2>/dev/null)" && break
  done
  [ -n "${base:-}" ] || return 0
  git -C "$project" diff --name-only "$base" HEAD 2>/dev/null \
    | grep -E '\.(tsx|jsx|vue|svelte|css|scss|html)$' | grep -vE '(\.|/)(test|spec|stories)[./]|__tests__/' || true
}

# Print one line per unresolved review thread of a GitHub PR URL. Print nothing when gh is
# missing or the URL is not a PR, so the check never blocks work it cannot see.
pr_open_threads() {
  local url="$1" owner repo num
  [[ "$url" =~ github\.com/([^/]+)/([^/]+)/pull/([0-9]+) ]] || return 0
  owner="${BASH_REMATCH[1]}" repo="${BASH_REMATCH[2]}" num="${BASH_REMATCH[3]}"
  command -v gh >/dev/null || return 0
  gh api graphql -F o="$owner" -F r="$repo" -F n="$num" -f query='
    query($o:String!,$r:String!,$n:Int!){repository(owner:$o,name:$r){pullRequest(number:$n){
      reviewThreads(first:100){nodes{isResolved path line comments(first:1){nodes{body}}}}}}}' \
    --jq '.data.repository.pullRequest.reviewThreads.nodes[] | select(.isResolved|not)
      | "  \(.path):\(.line // "-") \(.comments.nodes[0].body | gsub("\n";" ") | .[0:100])"' 2>/dev/null || true
}

# True when the PR body holds attached media, or when the check cannot run.
pr_has_media() {
  local url="$1" body
  [[ "$url" =~ github\.com/[^/]+/[^/]+/pull/[0-9]+ ]] || return 0
  command -v gh >/dev/null || return 0
  body="$(timeout 15 gh pr view "$url" --json body --jq .body 2>/dev/null)" || return 0
  grep -qE 'github\.com/user-attachments/|!\[[^]]*\]\(https?://' <<<"$body"
}

check_noskip() {
  local file="$1" id="$2" reason="${3:-}" ui
  case " $NOSKIP " in
    *" $id "*) if any_build_done "$file"; then die "'$id' cannot be skipped after code was built. Run it."; fi ;;
  esac
  if [ "$id" = acceptance ] && [ -n "$reason" ] && [[ "$reason" != "user waived acceptance: "?* ]]; then
    die "'acceptance' cannot be skipped. Only the user's message that names it can waive it: 'user waived acceptance: <quote>'."
  fi
  if [ "$id" = screens ] && rows "$file" | awk -F'\t' '$1 == "x" && $2 == "ui" { f = 1 } END { exit !f }'; then
    die "'screens' cannot be skipped: the ui step ran, so screens change. Show the canvas screens to the user and wait for the approval."
  fi
  # Built code needs its proof. Only the user can waive it, and the waiver names the step.
  if [ "$id" = proof ] && any_build_done "$file" && [[ "$reason" != "user waived proof: "?* ]]; then
    die "'proof' cannot be skipped after code was built. Run evidence-check.sh. Only the user's message that names the proof can waive it: 'user waived proof: <quote>'."
  fi
  # A changed screen needs the qa-ui agent, also a new value shown by an existing component.
  # A waiver of the mobile check is not a waiver of qa-ui.
  if [ "$id" = qa-ui ] && any_build_done "$file" && [[ "$reason" != "user waived qa-ui: "?* ]]; then
    ui="$(ui_files "$file" | head -5)"
    [ -z "$ui" ] || die "'qa-ui' cannot be skipped: the branch changes UI files:
$ui
Run the qa-ui agent. Only the user's message that names qa-ui can waive it: use 'skip' with that quote after 'user waived qa-ui:'."
  fi
}

cmd_init() {
  local file="$1" flow="$2" project="$PWD" plan="" steps
  shift 2
  while [ $# -gt 0 ]; do
    case "$1" in
      --project) project="$2"; shift 2 ;;
      --plan) plan="$2"; shift 2 ;;
      *) die "unknown flag $1" ;;
    esac
  done
  file="$(abspath "$file")"
  steps="$FLOWS/$flow.steps"
  [ -f "$steps" ] || die "unknown flow '$flow' (no $steps)"
  if [ ! -f "$file" ]; then
    mkdir -p "$(dirname "$file")"
    {
      printf '# Workflow: %s\n\n' "$flow"
      printf 'Project: %s\n' "$project"
      [ -n "$plan" ] && printf 'Plan: %s\n' "$plan"
      printf 'Started: %s\n\n## Steps\n\n' "$(now)"
      local f
      for f in "$steps" $(awk '/^@include / { print $2 }' "$steps"); do
        case "$f" in /*) ;; *) f="$FLOWS/$f" ;; esac
        awk -F'|' '!/^#/ && !/^@/ && NF >= 2 { printf "- [ ] %s | %s | \n", $1, $2 }' "$f"
      done
      printf '\n## Log\n\n'
    } >"$file"
    if has_row "$file" setup; then set_row "$file" setup x "$file"; fi
    log_line "$file" "init $flow"
  fi
  printf '[workflow-gate] tracking %s\n' "$file"
  earlier_constraints "$file"
  cmd_status "$file"
}

# The user's rules for a product outlive one run. List the constraints.md of earlier runs of the
# same project, so a new run reads them before it plans.
earlier_constraints() {
  local project remote f p c list=""
  project="$(sed -n 's/^Project: //p' "$1" | head -1)"
  [ -n "$project" ] || return 0
  # Worktrees of one repository have different paths, so match on the origin URL too.
  remote="$(git -C "$project" remote get-url origin 2>/dev/null)" || remote=""
  for f in "$HOME"/.claude/*-runs/*/chain.md "$HOME"/.codex/*-runs/*/chain.md; do
    [ -f "$f" ] && [ "$f" != "$1" ] || continue
    p="$(sed -n 's/^Project: //p' "$f" | head -1)"
    [ "$p" = "$project" ] || { [ -n "$remote" ] && [ "$(git -C "$p" remote get-url origin 2>/dev/null)" = "$remote" ]; } || continue
    c="$(dirname "$f")/constraints.md"
    [ -s "$c" ] && list+="  $c"$'\n'
  done
  [ -z "$list" ] || printf 'Earlier constraints of this project. Read them before you plan, and copy each one that still holds:\n%s' "$list"
}

# Write the "Plan:" line in the header, after "Project:". Replace it when it exists.
cmd_plan() {
  local file="$1" plan="${2:-}" tmp
  [ -n "$plan" ] || die "plan <file> <plan-path>"
  tmp="$(mktemp)"
  PLAN="$plan" awk '
    /^## Steps/ { body = 1 }
    !body && /^Plan: / { next }
    { print }
    !body && /^Project: / { print "Plan: " ENVIRON["PLAN"]; put = 1 }
    END { exit !put }' "$file" >"$tmp" || { rm -f "$tmp"; die "no 'Project:' line in $file"; }
  mv "$tmp" "$file"
  log_line "$file" "plan $plan"
}

cmd_add() {
  local file="$1" id="$2" title="$3" after="" tmp
  shift 3
  [ "${1:-}" = "--after" ] && after="$2"
  has_row "$file" "$id" && die "step '$id' already exists"
  tmp="$(mktemp)"
  if [ -n "$after" ]; then
    has_row "$file" "$after" || die "no step '$after' in $file"
    # Insert after the last row whose id is <after> or starts with "<after>.".
    ROW="- [ ] $id | $title | " AFTER="$after" awk '
      { line[NR] = $0 }
      /^- \[.\] / { split(substr($0, 7), p, " \\| "); if (p[1] == ENVIRON["AFTER"] || index(p[1], ENVIRON["AFTER"] ".") == 1) last = NR }
      END { for (i = 1; i <= NR; i++) { print line[i]; if (i == last) print ENVIRON["ROW"] } }' "$file" >"$tmp"
  else
    ROW="- [ ] $id | $title | " awk '
      { line[NR] = $0 } /^- \[.\] / { last = NR }
      END { for (i = 1; i <= NR; i++) { print line[i]; if (i == last) print ENVIRON["ROW"] } }' "$file" >"$tmp"
  fi
  mv "$tmp" "$file"
  log_line "$file" "added $id"
}

cmd_done() {
  local file="$1" id="$2" evidence="${3:-}"
  [ -n "$evidence" ] || die "done needs evidence: a path, a URL or a command and its result"
  # The first word is a path when it holds two or more segments (/a/b, ~/a). A slash command
  # such as "/deep-review: 0 HIGH" is not a path.
  local first="${evidence%% *}"
  case "$first" in
    /*/*|~/*) [ -e "${first/#\~/$HOME}" ] || die "evidence path does not exist: $first" ;;
  esac
  # A visual check is proved by images, not by a sentence that the check ran.
  case "$id" in
    visual*|qa-ui*)
      local img="${first/#\~/$HOME}"
      if [ -d "$img" ]; then
        [ -n "$(find "$img" -maxdepth 3 -type f \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \) -print -quit)" ] \
          || die "'$id' needs images: $first holds no png, jpg or webp"
      else
        case "$img" in
          *.png|*.PNG|*.jpg|*.jpeg|*.webp) [ -f "$img" ] || die "'$id' needs images: $first does not exist" ;;
          *) die "'$id' needs images: give a folder of screenshots or an image file, not '$evidence'" ;;
        esac
      fi
      ;;
    report)
      # The run report is a page the user reads, not a PR link or a sentence. An agent's own
      # step file ends with a reply to its coordinator, not a page.
      [ "$(basename "$file")" = chain.md ] && case "$first" in
        *.html) [ -f "${first/#\~/$HOME}" ] || die "'report' needs the report page: $first does not exist" ;;
        *) die "'report' needs the path of the report page (index.html), not '$evidence'" ;;
      esac
      ;;
    pr)
      # A PR with an open review thread is not done: reply and resolve it (address-pr-comments).
      local open_threads
      open_threads="$(pr_open_threads "$first")"
      [ -z "$open_threads" ] || die "'pr' has unresolved review threads. Run address-pr-comments, then mark it again:
$open_threads"
      # GitHub shows a Mermaid block that does not parse as a broken diagram.
      local pr_body_file
      pr_body_file="$(mktemp)"
      if [[ "$first" =~ github\.com/[^/]+/[^/]+/pull/[0-9]+ ]] && command -v gh >/dev/null \
        && timeout 15 gh pr view "$first" --json body --jq .body >"$pr_body_file" 2>/dev/null; then
        "$HERE/check-mermaid.sh" "$pr_body_file" \
          || { rm -f "$pr_body_file"; die "'pr' has a Mermaid diagram that does not parse. Fix pr-body.md, run gh pr edit --body-file, then mark it again."; }
      fi
      rm -f "$pr_body_file"
      # After QA, the PR shows what QA saw: attached screenshots or videos, not a sentence.
      if rows "$file" | awk -F'\t' '$1 == "x" && $2 == "qa-business" { f = 1 } END { exit !f }' \
        && ! pr_has_media "$first"; then
        die "'pr' needs evidence: QA ran, but the PR body has no attached screenshot or video. Attach the QA media under ## Evidence (ship-it references/evidence.md). A fix shows before and after."
      fi
      ;;
    acceptance)
      # The user agrees on "done" before the plan. The agent cannot approve its own criteria.
      [ -s "$(dirname "$file")/acceptance.md" ] \
        || die "'acceptance' needs $(dirname "$file")/acceptance.md (skills/_shared/acceptance.md)"
      [[ "$evidence" =~ ^user\ approved:\ .+ ]] \
        || die "'acceptance' needs the user's approval of acceptance.md: 'user approved: <quote>'. Show it to the user first."
      ;;
    red)
      # A bug fix starts from a test that fails on the defect. A test that never ran, or that
      # fails because it cannot load, proves nothing about the defect.
      local log="${first/#\~/$HOME}"
      [ -s "$log" ] || die "'red' needs the log of the failing test run (red.log)"
      local code
      code="$(grep -oE '^exit=[0-9]+' "$log" | tail -1 | cut -d= -f2)"
      [ -n "$code" ] || die "'red' needs an 'exit=<code>' line at the end of $log"
      [ "$code" != 0 ] || die "'red': the test passed before the fix (exit=0). It does not reproduce the defect."
      ! grep -qiE 'no tests ran|collected 0 items|no tests? (were )?found|no test files found' "$log" \
        || die "'red': no test ran. Point the command at the new test."
      ! grep -qE 'ModuleNotFoundError|ImportError|SyntaxError|Cannot find module|ReferenceError: .* is not defined' "$log" \
        || die "'red': the test fails to load, not on the defect. Make it fail on the wrong behavior."
      ;;
    screens)
      # The user approves the screens, not the agent. A plan approval does not cover them.
      [[ "$evidence" =~ ^user\ approved:\ .+ ]] \
        || die "'screens' needs the user's approval of the canvas screens: 'user approved: <quote>'. Show the screens to the user first."
      ;;
    proof)
      # Each requirement of the plan needs a passing proof at HEAD, checked, not claimed.
      local plan project
      plan="$(sed -n 's/^Plan: //p' "$file" | head -1)"
      project="$(sed -n 's/^Project: //p' "$file" | head -1)"
      [ -n "$plan" ] || die "'proof' needs a 'Plan:' line in $file (init --plan)"
      # Each id that the user accepted needs a row in the plan's Evidence map.
      local acc missing
      acc="$(dirname "$file")/acceptance.md"
      if [ -s "$acc" ]; then
        missing="$(grep -v 'Out of scope' "$acc" | grep -oE '\b(R|BR|EC)-[0-9]{3}\b' | sort -u | while read -r id; do
          awk '/^## /{m=($0 ~ /^## Evidence map/)} m' "$plan" | grep -qw -- "$id" || echo "$id"; done)"
        [ -z "$missing" ] || die "'proof': the plan's Evidence map leaves out accepted ids: $(echo $missing)"
      fi
      # The check runs the test and command proofs, so it comes after the cheap map check.
      "$HERE/evidence-check.sh" "$plan" "${first/#\~/$HOME}" --repo "${project:-$PWD}" >&2 \
        || die "'proof' needs a passing evidence check, not '$evidence'"
      ;;
  esac
  set_row "$file" "$id" x "$evidence"
  log_line "$file" "done $id: $evidence"
  final_handoff "$file"
}

# The last step is done: say what the final message to the user must hold. Without this, the
# report sits in the run folder and the user never sees it.
final_handoff() {
  [ "$(left_count "$1")" = 0 ] || return 0
  local report
  report="$(rows "$1" | awk -F'\t' '$1 == "x" && $2 == "report" { split($4, w, " "); print w[1] }')"
  printf 'All steps are done. Your final message to the user must hold: what was needed, the result, what the user can expect next, and the evidence for each requirement.\n'
  [ -z "$report" ] || printf 'Give the run report link (artifact) and its path: %s\n' "$report"
}

cmd_mark() {
  local file="$1" id="$2" mark="$3" verb="$4" text="${5:-}"
  [ -n "$text" ] || die "$verb needs a reason"
  [ "$mark" = "-" ] && check_noskip "$file" "$id" "$text"
  set_row "$file" "$id" "$mark" "$verb: $text"
  log_line "$file" "$verb $id: $text"
}

cmd_close() {
  local file="$1" reason="${2:-}" id r
  [ -n "$reason" ] || die "close needs a reason"
  for id in $(rows "$file" | awk -F'\t' '$1 == " " || $1 == "~" || $1 == "!" { print $2 }'); do
    r=""
    [ "$id" = proof ] && r="$reason"
    check_noskip "$file" "$id" "$r"
    set_row "$file" "$id" - "skipped: $reason"
  done
  log_line "$file" "closed: $reason"
}

cmd_reopen() {
  local file="$1" reason="${2:-}" id n=0
  [ -n "$reason" ] || die "reopen needs the reason that close used"
  for id in $(rows "$file" | awk -F'\t' -v r="skipped: $reason" '$1 == "-" && $4 == r { print $2 }'); do
    set_row "$file" "$id" " " ""
    n=$((n + 1))
  done
  log_line "$file" "reopened $n steps closed with: $reason"
}

cmd_status() {
  local file="$1"
  rows "$file" | awk -F'\t' '
    $1 == "x" { done = done "  done     " $2 "\n" }
    $1 == "-" { done = done "  skipped  " $2 " (" $4 ")\n" }
    $1 == "~" { open = open "  waiting  " $2 " — " $3 " (" $4 ")\n" }
    $1 == "!" { open = open "  blocked  " $2 " — " $3 " (" $4 ")\n" }
    $1 == " " { open = open "  todo     " $2 " — " $3 "\n"; if (!next_) next_ = $2 " — " $3 }
    END {
      printf "Done:\n%s", (done ? done : "  none\n")
      printf "Left:\n%s", (open ? open : "  none\n")
      printf "Next: %s\n", (next_ ? next_ : "none")
    }'
}

cmd_check() {
  local file="$1"
  [ -f "$file" ] || die "no step file $file"
  # A waiting or blocked step is a legitimate stop: a worker runs, or the user must answer.
  if rows "$file" | awk -F'\t' '$1 == "~" || $1 == "!" { f = 1 } END { exit !f }'; then exit 0; fi
  if rows "$file" | awk -F'\t' '$1 == " " { f = 1 } END { exit !f }'; then
    printf 'Next: %s\n' "$(next_open "$file")"
    exit 1
  fi
  exit 0
}

[ $# -ge 2 ] || { sed -n '2,26p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }
cmd="$1"; file="$2"; shift 2
[ "$cmd" = init ] || [ -f "$file" ] || die "no step file $file. Run init first."
case "$cmd" in
  init)   [ $# -ge 1 ] || die "init <file> <flow>"; cmd_init "$file" "$@" ;;
  plan)   [ $# -ge 1 ] || die "plan <file> <plan-path>"; cmd_plan "$file" "$1" ;;
  add)    [ $# -ge 2 ] || die "add <file> <id> <title>"; cmd_add "$file" "$@" ;;
  done)   [ $# -ge 1 ] || die "done <file> <id> <evidence>"; cmd_done "$file" "$@" ;;
  skip)   [ $# -ge 1 ] || die "skip <file> <id> <reason>"; cmd_mark "$file" "$1" - skipped "${2:-}" ;;
  wait)   [ $# -ge 1 ] || die "wait <file> <id> <what>"; cmd_mark "$file" "$1" "~" waiting "${2:-}" ;;
  block)  [ $# -ge 1 ] || die "block <file> <id> <question>"; cmd_mark "$file" "$1" "!" blocked "${2:-}" ;;
  todo)   [ $# -ge 1 ] || die "todo <file> <id>"; set_row "$file" "$1" " " ""; log_line "$file" "reopened $1" ;;
  close)  cmd_close "$file" "${1:-}" ;;
  log)    [ $# -ge 1 ] || die "log <file> <text>"; log_line "$file" "$1" ;;
  reopen) cmd_reopen "$file" "${1:-}" ;;
  status) cmd_status "$file" ;;
  check)  cmd_check "$file" ;;
  *) die "unknown command $cmd" ;;
esac
