#!/usr/bin/env bash
# Negative cases of evidence-check.sh: proof that does not exist or cannot fail is refused.
set -uo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
check="$here/executable_evidence-check.sh"
[ -f "$check" ] || check="$here/evidence-check.sh"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
git init -q "$T/repo"
commit() { git -C "$T/repo" -c user.email=t@t -c user.name=t -c commit.gpgsign=false commit -q --allow-empty -m "$1"; }
commit base
old="$(git -C "$T/repo" rev-parse --short=7 HEAD)"
echo code >"$T/repo/app" && git -C "$T/repo" add app && commit code
sha="$(git -C "$T/repo" rev-parse --short=7 HEAD)"
pass=0 fail=0 n=0

# t <name> <want exit> <kind> <proof> <result> [extra tsv row]
t() {
  n=$((n + 1))
  local run="$T/run$n"
  mkdir -p "$run"
  printf 'R-001 PASS handles a timeout failure at %s\n' "$sha" >"$run/good.md"
  printf 'R-001 PASS at %s\n' "$old" >"$run/stale.md"
  printf 'R-002 PASS at %s\n' "$sha" >"$run/other.md"
  printf 'R-001 FAIL at %s\n' "$sha" >"$run/failed.md"
  printf 'R-001 GO\nR-001 Failed at %s\n' "$sha" >"$run/failed3.md"
  printf 'R-001: No-GO at %s\n' "$sha" >"$run/nogo.md"
  printf '| R-001 | PASS | FAIL (timeout) |\n%s\n' "$sha" >"$run/cell.md"
  printf 'R-001 GO\nR-001 step 2: FAIL\n%s\n' "$sha" >"$run/step.md"
  printf '| R-001 | PASS | Failed on step 2 |\n%s\n' "$sha" >"$run/onstep.md"
  printf '| R-001 | PASS | Skipped on mobile |\n%s\n' "$sha" >"$run/mobile.md"
  printf 'R-001 GO\nR-001 step 2: SKIPPED\n%s\n' "$sha" >"$run/later.md"
  { echo 'R-001 FAIL'; awk 'BEGIN { for (i = 0; i < 20000; i++) print "R-001 PASS padding padding" }'; echo "$sha"; } >"$run/big.md"
  printf '| R-001 | PASS button label | SKIPPED |\n%s\n' "$sha" >"$run/skipped.md"
  printf '| R-001 | shows a failure toast | **PASS** |\n%s\n' "$sha" >"$run/table.md"
  printf 'R-001 see notes at %s\n' "$sha" >"$run/silent.md"
  printf 'R-001 GO\n| R-001 | x | Failed |\n%s\n' "$sha" >"$run/failed2.md"
  printf '## Evidence map\n| id | covers | proof | kind |\n|---|---|---|---|\n| R-001 | x | %s | %s |\n' "$4" "$3" >"$run/plan.md"
  : >"$run/evidence.tsv"
  [ -z "$5" ] || printf 'R-001\tx\t%s\t%s\t%s\n' "$4" "$5" "$sha" >"$run/evidence.tsv"
  [ -z "${6:-}" ] || printf '%s\n' "$6" >>"$run/evidence.tsv"
  bash "$check" "$run/plan.md" "$run/evidence.tsv" --repo "$T/repo" >"$T/out" 2>&1
  local got=$?
  if [ "$got" = "$2" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL $1: exit $got, want $2: $(cat "$T/out")"; fi
}

t "report exists and is bound" 0 qa good.md pass
t "report missing" 1 qa missing-recording.mp4 pass
t "report at another commit" 1 review stale.md pass
t "report for another id" 1 qa other.md pass
t "report says FAIL" 1 qa failed.md pass
t "the tsv is not a report" 1 qa evidence.tsv pass
t "url is not a report" 1 qa https://example.com/r pass
t "real command" 0 command "test -n x" ""
t "redirects and quoted separators are fine" 0 command "test -n 'a;b&c' && ls . >/dev/null 2>&1" ""
for noop in true ':' 'exit 0' 'echo ok' '/usr/bin/true' 'true;' 'false; exit 0' 'false; true' 'false || echo ok' 'false || /bin/true' 'false & test -d .' 'false | cat'; do
  t "no-op: $noop" 1 command "$noop" ""
done
t "deferral with a quote" 0 qa none 'deferred by user: "later"'
t "deferral with an empty quote" 1 qa none 'deferred by user: ""'
t "pass row with no proof" 1 qa "" pass
t "report without a verdict" 1 qa silent.md pass
t "skipped row whose claim says PASS" 1 qa skipped.md pass
t "a later Failed line" 1 qa failed3.md pass
t "No-GO in any case" 1 qa nogo.md pass
t "a short row is bad input" 2 command "false" "" "$(printf 'R-001\tx\tfalse\tdeferred by user: "x"')"
t "a failure cell with a note" 1 qa cell.md pass
t "a failed step after GO" 1 qa step.md pass
t "failed on a step" 1 qa onstep.md pass
t "skipped on mobile" 1 qa mobile.md pass
t "a later skipped step" 1 qa later.md pass
t "an early FAIL in a large report" 1 qa big.md pass
t "table verdict cell" 0 qa table.md pass
t "report says Failed" 1 qa failed2.md pass
t "a deferral beside a pass" 1 qa good.md pass "$(printf 'R-001\tx\tgood.md\tdeferred by user: "x"\t%s' "$sha")"
t "a forged pass beside a deferred command" 1 command "false" 'deferred by user: "x"' "$(printf 'R-001\tx\tfalse\tpass\t%s' "$sha")"
t "two proof lines" 1 qa good.md pass "$(printf 'R-001\tx\tgood.md\tpass\t%s' "$sha")"

t "two command rows" 1 command "test -n x" pass "$(printf 'R-001\tx\ttest -n x\tpass\t%s' "$sha")"
t "a fail row then a pass row" 1 qa good.md fail "$(printf 'R-001\tx\tgood.md\tpass\t%s' "$sha")"
bash "$check" "$T/run$n/plan.md" "$T/run$n/evidence.tsv" --repo "$T/repo" >/dev/null 2>&1 && { fail=$((fail + 1)); echo "FAIL retry accepts a duplicate"; }
timeout_bin="$(command -v timeout || command -v gtimeout || true)"
${timeout_bin:+$timeout_bin 5} bash "$check" "$T/run$n/plan.md" "$T/run$n/evidence.tsv" --repo >/dev/null 2>&1
[ $? = 2 ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL bare --repo"; }
unanswered='not run: http://localhost did not answer'
t "unreachable qa blocks" 1 qa none "$unanswered"
if bash "$check" "$T/run$n/plan.md" "$T/run$n/evidence.tsv" --repo "$T/repo" --draft >"$T/out" 2>&1; then grep -q "NOT RUN.*R-001" "$T/out" && pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL draft: $(cat "$T/out")"; fi

echo "$pass passed, $fail failed"
[ "$fail" = 0 ]
