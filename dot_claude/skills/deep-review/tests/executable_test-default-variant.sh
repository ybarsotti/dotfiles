#!/usr/bin/env bash
# The default variant must be the same in SKILL.md, the command and dispatch.sh.
set -eufo pipefail
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)
# shellcheck source=/dev/null
. "${ROOT}/dot_claude/skills/_shared/executable_assert.sh"
D="${ROOT}/dot_claude"
sk=$(grep -c 'default `"single"`' "$D/skills/deep-review/SKILL.md" || true)
cmd=$(grep -c 'default: "single"' "$D/commands/deep-review.md" || true)
dis=$(grep -c '^VARIANT="single"' "$D/skills/deep-review/scripts/executable_dispatch.sh" || true)
assert_eq "$sk" "1" "SKILL.md names single as the default variant"
assert_eq "$cmd" "1" "command names single as the default variant"
assert_eq "$dis" "1" "dispatch.sh defaults to single"
assert_summary
