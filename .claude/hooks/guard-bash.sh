#!/usr/bin/env bash
# PreToolUse hook for Bash. Blocks destructive or policy-breaking commands.
# Exit 2 = block the tool call and show the message to Claude.
set -euo pipefail
input=$(cat)
raw=$(printf '%s' "$input" | jq -r '.tool_input.command // empty')
[ -z "$raw" ] && exit 0

# Only inspect the command itself, not the *content* of heredocs (otherwise writing a
# file that merely mentions "git push --force" would be blocked).
cmd=$(printf '%s\n' "$raw" | awk '
  skip { if ($0 == term) skip = 0; next }
  { print }
  match($0, /<<-?[ \t]*[^A-Za-z_ \t]?[A-Za-z_][A-Za-z0-9_]*/) {
    t = substr($0, RSTART, RLENGTH); sub(/^<<-?[ \t]*/, "", t); sub(/^[^A-Za-z_]/, "", t); term = t; skip = 1
  }')

deny() { echo "BLOCKED by .claude/hooks/guard-bash.sh: $1" >&2; echo "Command was: $(printf '%s' "$cmd" | head -c 300)" >&2; exit 2; }

case "$cmd" in
  *"git push"*"--force"*|*"git push -f"*) deny "force-push is not allowed; open a PR and let CI decide." ;;
  *"git reset --hard"*|*"git clean -fd"*|*"git checkout -- ."*|*"git restore ."*) deny "discarding working-tree changes is not allowed; stash or commit instead." ;;
  *"git commit"*"--no-verify"*) deny "pre-commit hooks must not be skipped." ;;
  *"git push"*" main"*|*"git push"*":main"*) deny "never push to main directly; work on a feature branch and open a PR." ;;
  *"db:drop"*|*"db:reset"*|*"db:schema:load"*|*"db:purge"*) deny "destructive database commands are not allowed; use db:migrate / db:rollback." ;;
  *"rm -rf"*|*"rm -fr"*|*"rm -r "*) deny "recursive delete is not allowed; delete specific files with git rm." ;;
  *"curl"*"| sh"*|*"curl"*"| bash"*|*"wget"*"| sh"*) deny "piping remote scripts into a shell is not allowed." ;;
  *"gem install"*) deny "no global gem installs; use bundle add <gem> so the Gemfile and lock change inside the PR." ;;
  *"RAILS_ENV=production"*|*"rails credentials:edit"*) deny "production and credentials operations are reserved for humans." ;;
esac

# Force-push via a "+refspec" (git push origin +main). Anchored so that an unrelated "+"
# later in the command (a commit message, an arithmetic expression) is not a false positive.
if printf '%s' "$cmd" | grep -Eq 'git push[^|;&]* \+[A-Za-z0-9_/]'; then
  deny "force-push via +refspec is not allowed; open a PR and let CI decide."
fi
# Short form of --no-verify, anchored to the git commit invocation itself so that an
# unrelated "-n" later in the command (grep -n, head -n) is not a false positive.
if printf '%s' "$cmd" | grep -Eq 'git commit[^|;&]* -n( |$)'; then
  deny "pre-commit hooks must not be skipped."
fi

# Files only humans may change. The Edit/Write tools are covered by guard-edit.sh and
# permissions.deny; this closes the "write it with a shell redirect instead" loophole.
protected='(\.claude/(settings\.json|hooks/)|\.githooks/|\.github/workflows/|\.rubocop\.yml|\.rspec|spec/(spec|rails)_helper\.rb|test/test_helper\.rb|config/ci\.rb|db/schema\.rb|config/master\.key|config/credentials|Gemfile\.lock)'
writers='(>|>>|\btee\b|\bsed +-i|\bcp\b|\bmv\b|\brm\b|\bchmod\b|\btruncate\b|\bpython3?\b|\bruby +-e|\bperl\b|\bgit +checkout +--|\bgit +restore\b)'
# 2>&1, >&2 and >/dev/null are not writes to a file; drop them before looking for writers.
cmd_w=$(printf '%s' "$cmd" | sed -E 's/[0-9]?>&[0-9]//g; s/>>?[[:space:]]*\/dev\/null//g')
if printf '%s' "$cmd" | grep -Eq "$protected" && printf '%s' "$cmd_w" | grep -Eq "$writers"; then
  deny "guardrail configuration and generated files are owned by humans (see CODEOWNERS); reading is fine, writing is not."
fi

# Guard: tests must not be silently excluded from the gate.
if printf '%s' "$cmd" | grep -Eq 'COVERAGE=false|--exclude-pattern|rubocop.*--only'; then
  echo "WARNING (guard-bash.sh): you are narrowing a quality gate. Allowed for local iteration only; the Stop hook and CI still run the full gate." >&2
fi
exit 0
