#!/usr/bin/env bash
# Stop hook: Claude may not declare the task finished while the quality gate is red.
# Runs the same checks as CI (minus the slow security scans) and blocks the stop
# with the failure output so Claude fixes it instead of handing broken work back.
set -uo pipefail
input=$(cat)
# Prevent infinite loops: if we already blocked once and Claude is stopping again, let it.
if [ "$(printf '%s' "$input" | jq -r '.stop_hook_active // false')" = "true" ]; then
  exit 0
fi
cd "${CLAUDE_PROJECT_DIR:-$PWD}"

# Nothing changed -> nothing to gate.
if git diff --quiet && git diff --cached --quiet && [ -z "$(git ls-files --others --exclude-standard)" ]; then
  exit 0
fi

fail() { echo "STOP BLOCKED by .claude/hooks/stop-gate.sh: $1" >&2; echo "$2" | tail -n 60 >&2; echo "Fix the problem, then finish. Do not relax the gate." >&2; exit 2; }

out=$(bin/rubocop --format simple 2>&1) || fail "RuboCop is red." "$out"
out=$(bin/rspec 2>&1)                   || fail "Specs or coverage gate are red." "$out"
if [ -x bin/brakeman ]; then   # Rails projects; plain Ruby has no Brakeman
  out=$(bin/brakeman --quiet --no-pager --exit-on-warn --exit-on-error 2>&1) || fail "Brakeman found a security warning." "$out"
fi
exit 0
