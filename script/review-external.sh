#!/usr/bin/env bash
# Independent review by a second model (OpenAI Codex CLI), posted to the PR like /review does.
#   script/review-external.sh <pr-or-issue>     review the PR (an issue number finds the open PR that closes it), post "## External review" on it and the issue
#   script/review-external.sh                    review the current branch against main, print only
# Same checklist as the Claude reviewer (.claude/agents/reviewer.md), so the two reviews are comparable.
# Codex runs read-only; this script does the checkout and the posting. Model: CODEX_MODEL or ~/.codex/config.toml.
# Dedup: skipped when the newest External review on the PR already names the current head SHA.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
PR="${1:-}"
command -v codex >/dev/null || { echo "codex CLI not found (npm i -g @openai/codex)"; exit 1; }

if [ -n "$PR" ] && ! gh pr view "$PR" --json url >/dev/null 2>&1; then
  # issue number given: find the open PR that closes it
  # (--json url, not number: gh answers "number" without asking GitHub, so an issue number looked like a PR)
  FOUND="$(gh pr list --state open --json number,body --jq ".[] | select(.body | test(\"(?i)(close[sd]?|fix(es|ed)?|resolve[sd]?) #$PR\\\\b\")) | .number" | head -1)"
  [ -n "$FOUND" ] || { echo "#$PR is not a PR and no open PR closes issue #$PR"; exit 1; }
  echo "== issue #$PR is closed by PR #$FOUND"; PR="$FOUND"
fi
if [ -n "$PR" ]; then
  gh pr checkout "$PR" >/dev/null && git pull -q --ff-only
  git fetch -q origin main
  BASE=origin/main
  TICKET="$(gh pr view "$PR" --json title,body --jq '"PR: " + .title + "\n\n" + .body')"
  ISSUE="$(gh pr view "$PR" --json body --jq .body | grep -oiE '(closes|fixes|resolves) #[0-9]+' | head -1 | grep -oE '[0-9]+' || true)"
else
  BASE=main
  NUM="$(git branch --show-current | sed -n 's|^[a-z]*/\([0-9]\{1,4\}\)-.*|\1|p')"   # feat/0001-slug -> 0001
  TICKET="$( { [ -n "$NUM" ] && cat tickets/$(printf '%04d' "$((10#$NUM))")-*.md; } 2>/dev/null || echo "(no ticket found for this branch; review the diff on its own)")"
fi
SHA="$(git rev-parse --short HEAD)"
MODEL="${CODEX_MODEL:-$(sed -n 's/^model *= *"\(.*\)"/\1/p' ~/.codex/config.toml 2>/dev/null | head -1)}"
HEADER="## External review (codex${MODEL:+ $MODEL}), head $SHA"

if [ -n "$PR" ] && gh pr view "$PR" --json comments --jq '[.comments[] | select(.body | startswith("## External review"))] | last | .body' 2>/dev/null | grep -q "head $SHA"; then
  echo "External review for head $SHA already posted on PR #$PR; nothing to do."; exit 0
fi

mkdir -p tmp
OUT="tmp/external-review-$SHA.md"
CHECKLIST="$(sed '1,/^---$/{/^---$/!d;};1,/^---$/d' .claude/agents/reviewer.md)"   # agent body without front matter
PROMPT="$(cat <<EOF
You are an independent code reviewer, a different model from the one that wrote this branch.
Review ONLY; change nothing. The diff under review is: git diff $BASE...HEAD
Read CLAUDE.md, docs/ARCHITECTURE.md and docs/DEFINITION_OF_DONE.md first.

The ticket this branch implements:
$TICKET

$CHECKLIST

Number findings per severity (BLOCKER 1, BLOCKER 2, SHOULD 1, ...). Cite file:line. Trace at least one acceptance
criterion through the code. Be concrete and short: a reviewer who did not see the branch must be able to act on each
finding. Your final message is the review, in Markdown, starting with a one-paragraph summary and ending with exactly
one line: VERDICT APPROVE blockers=0 shoulds=<n> nits=<n>  or  VERDICT REQUEST_CHANGES blockers=<n> shoulds=<n> nits=<n>
EOF
)"

echo "== codex${MODEL:+ ($MODEL)} reviewing $(git branch --show-current) at $SHA against $BASE"
codex exec --sandbox read-only --ephemeral ${MODEL:+-m "$MODEL"} -o "$OUT" "$PROMPT" >"$OUT.log" 2>&1 \
  || { echo "codex failed; last lines of $OUT.log:"; tail -20 "$OUT.log"; exit 1; }
[ -s "$OUT" ] || { echo "codex produced no review; see $OUT.log"; exit 1; }
{ echo "$HEADER"; echo; cat "$OUT"; } > "$OUT.post" && mv "$OUT.post" "$OUT"

if [ -n "$PR" ]; then
  gh pr comment "$PR" --body-file "$OUT" >/dev/null && echo "  posted on PR #$PR"
  if [ -n "$ISSUE" ]; then
    { echo "External review of PR #$PR (head $SHA) by codex${MODEL:+ $MODEL}:"; echo; sed -n '/^## External review/,$p' "$OUT" | tail -n +3; } > "$OUT.issue"
    gh issue comment "$ISSUE" --body-file "$OUT.issue" >/dev/null && echo "  posted on issue #$ISSUE"; rm -f "$OUT.issue"
  fi
  echo "  next: /fix $PR  (reads the newest External or Local review), then merge by hand"
else
  cat "$OUT"
fi
