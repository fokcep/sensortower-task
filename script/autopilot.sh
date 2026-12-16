#!/usr/bin/env bash
# Autopilot: work through the ai-ready backlog one ticket at a time, headless.
#   script/autopilot.sh [--max-tickets N] [--dry-run]
# Per ticket: claim (label ai-in-progress) -> claude -p "/feature N" -> review -> /fix -> review ... up to
# MAX_ROUNDS -> CI green -> label ready-to-merge (a human merges) or, with AUTOPILOT_MERGE=1, squash-merge.
# Anything it cannot finish is labelled needs-human with a comment saying why, and the run moves on.
# GitHub is the dashboard: every transition is an issue comment; logs are in tmp/autopilot/.
#
# Env:  REVIEWER=claude|codex|both (claude)   MAX_ROUNDS=3   BUDGET_USD=5 per claude call   FIX_SHOULDS=1
#       AUTOPILOT_MERGE=0   MAX_TICKETS=10   CLAUDE_MODEL= (default model)
# Needs: gh logged in, claude on PATH, the kit's .claude/settings.json allow list (no permission prompts in -p
# mode: a denied command ends that step, which is the intended failure). The deny list and hooks stay active.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
REVIEWER="${REVIEWER:-claude}"; MAX_ROUNDS="${MAX_ROUNDS:-3}"; BUDGET_USD="${BUDGET_USD:-5}"; FIX_SHOULDS="${FIX_SHOULDS:-1}"
AUTOPILOT_MERGE="${AUTOPILOT_MERGE:-0}"; MAX_TICKETS="${MAX_TICKETS:-10}"; DRY=""
while [ $# -gt 0 ]; do case "$1" in --max-tickets) MAX_TICKETS="$2"; shift ;; --dry-run) DRY=1 ;; *) echo "unknown option: $1"; exit 1 ;; esac; shift; done

command -v gh >/dev/null && gh auth status >/dev/null 2>&1 || { echo "gh not logged in"; exit 1; }
[ -n "$DRY" ] || command -v claude >/dev/null || { echo "claude not on PATH"; exit 1; }
[ "$REVIEWER" = claude ] || command -v codex >/dev/null || { echo "REVIEWER=$REVIEWER needs the codex CLI"; exit 1; }
if [ -z "$DRY" ] && { ! git diff --quiet || ! git diff --cached --quiet || [ -n "$(git ls-files --others --exclude-standard)" ]; }; then
  echo "working tree is not clean; commit or stash your changes first (autopilot only stashes what its own steps leave behind):"; git status --short; exit 1
fi
[ "$(git branch --show-current)" = main ] || { echo "start from main (git switch main)"; exit 1; }
mkdir -p tmp/autopilot
LOCK=tmp/autopilot/lock
if ! mkdir "$LOCK" 2>/dev/null; then echo "another autopilot is running (tmp/autopilot/lock exists)"; exit 1; fi
trap 'rmdir "$LOCK" 2>/dev/null' EXIT
RUN="$(date +%Y%m%d-%H%M%S)"; RUNLOG="tmp/autopilot/run-$RUN.log"
log() { printf '%s  %s\n' "$(date +%H:%M:%S)" "$*" | tee -a "$RUNLOG" >&2; }   # stderr: callers may silence stdout
run() { if [ -n "$DRY" ]; then log "DRY: $*"; else "$@"; fi; }

note()    { run gh issue comment "$1" --body "$2" >/dev/null; }                      # note <issue> <text>
relabel() { run gh issue edit "$1" --remove-label "$2" --add-label "$3" >/dev/null; } # relabel <issue> <from> <to>
give_up() { # give_up <issue> <reason>
  log "#$1 needs human: $2"; relabel "$1" ai-in-progress needs-human
  note "$1" "Autopilot (run $RUN) stopped on this ticket: $2. Log: tmp/autopilot/$1-*.log on the machine that ran it."
}

claude_call() { # claude_call <issue> <step> <prompt>  -> prints the final message; logs one line per tool call, then the cost
  local out="tmp/autopilot/$1-$2.jsonl"
  if [ -n "$DRY" ]; then log "DRY: claude -p \"$3\""; echo "RESULT state=dry"; return 0; fi
  log "#$1 $2: claude -p \"$3\" (one line per tool call below; full stream in $out)"
  claude -p "$3" --output-format stream-json --verbose --permission-mode acceptEdits --max-budget-usd "$BUDGET_USD" \
    ${CLAUDE_MODEL:+--model "$CLAUDE_MODEL"} 2>"${out%.jsonl}.err" | tee "$out" |
    jq --unbuffered -r '
      if .type == "assistant" then (.message.content[]? | select(.type == "tool_use")
        | "  " + .name + ": " + ((.input.command // .input.file_path // .input.description // .input.pattern // "") | tostring | gsub("\n"; " ") | .[0:120]))
      elif .type == "result" then "  claude done: " + (.subtype // "?") + " turns=" + ((.num_turns // 0) | tostring) + " cost=$" + ((.total_cost_usd // 0) | tostring)
      else empty end' 2>/dev/null |
    while IFS= read -r l; do log "#$1 $2$l"; done || true
  jq -r 'select(.type == "result") | .result // empty' "$out" 2>/dev/null | tee "${out%.jsonl}.log"
}


PICKED=" "  # issues this run has claimed; in a dry run the labels never change, so this is what stops a repeat pick
stop_if_unavailable() { # stop_if_unavailable <issue> <step>: Claude itself failed (usage limit, credits, overload) -> not the ticket's fault.
  local err                      # Leave the ticket ai-ready, say so on the issue, end the run. Any other error falls through to give_up.
  err="$(jq -r 'select(.type == "result" and .is_error == true) | .result // "error"' "tmp/autopilot/$1-$2.jsonl" 2>/dev/null | head -c 300 | tr '\n' ' ')"
  case "$err" in
    "") return 0 ;;
    *limit*|*credit*|*overloaded*|*"rate"*|*"try again"*)
      log "#$1 $2: claude unavailable: $err"
      relabel "$1" ai-in-progress ai-ready
      note "$1" "Autopilot (run $RUN) paused here, not a fault of this ticket: $err. Left as ai-ready; run autopilot again later."
      clean_tree; log "run $RUN paused: $err"; exit 2 ;;
    *) log "#$1 $2: claude returned an error: $err"; return 0 ;;
  esac
}

pick_ticket() { # prints the lowest-priority-number open ai-ready issue whose dependencies are closed
  gh issue list --label ai-ready --state open --limit 100 --json number,body,labels --jq '
    map(select((.labels | map(.name)) as $l
      | ($l | index("ai-in-progress")) == null and ($l | index("needs-human")) == null and ($l | index("ready-to-merge")) == null))
    | map(. + {prio: ((.labels | map(.name) | map(select(startswith("priority:"))) | .[0] // "priority:99") | sub("priority:"; "") | tonumber)})
    | sort_by(.prio, .number) | .[] | "\(.number)\t\(.body | gsub("\n"; " "))"' |
  while IFS=$'\t' read -r num body; do
    case "$PICKED" in *" $num "*) continue ;; esac
    ok=1
    for dep in $(printf '%s' "$body" | grep -oiE 'depends on #[0-9]+' | grep -oE '[0-9]+'); do
      [ "$(gh issue view "$dep" --json state --jq .state 2>/dev/null)" = "CLOSED" ] || { ok=""; break; }
    done
    [ -n "$ok" ] && { echo "$num"; return 0; }
  done
  return 1
}

pr_for_issue() { # pr_for_issue <issue> -> open PR number that closes it
  gh pr list --state open --json number,body --jq ".[] | select(.body | test(\"(?i)(close[sd]?|fix(es|ed)?|resolve[sd]?) #$1\\\\b\")) | .number" | head -1
}

verdict_for() { # verdict_for <pr> <sha> -> "APPROVE 0 1" (verdict blockers shoulds) from the newest review of that head
  local body
  body="$(gh pr view "$1" --json comments --jq '[.comments[] | select(.body | test("^## (Local|External) review"))] | last | .body // ""')"
  case "$body" in *"$2"*) printf '%s\n' "$body" | grep -E '^VERDICT ' | tail -1 | sed -E 's/^VERDICT ([A-Z_]+).*blockers=([0-9]+).*shoulds=([0-9]+).*/\1 \2 \3/' ;; esac
}

review() { # review <issue> <pr>
  case "$REVIEWER" in
    claude) claude_call "$1" "review-$3" "/review $2" >/dev/null; stop_if_unavailable "$1" "review-$3" ;;
    codex)  run script/review-external.sh "$2" >>"$RUNLOG" 2>&1 || true ;;
    both)   claude_call "$1" "review-$3" "/review $2" >/dev/null; stop_if_unavailable "$1" "review-$3"; run script/review-external.sh "$2" >>"$RUNLOG" 2>&1 || true ;;
  esac
}

owner_only_paths() { # owner_only_paths <pr> -> changed files that CODEOWNERS reserves for humans
  gh pr view "$1" --json files --jq '.files[].path' | grep -E '^(\.github/|\.claude/|Gemfile$|spec/spec_helper\.rb|spec/rails_helper\.rb|\.rubocop\.yml|config/ci\.rb|db/schema\.rb)' || true
}

clean_tree() { # park anything a failed step left behind, back to main
  if ! git diff --quiet || ! git diff --cached --quiet || [ -n "$(git ls-files --others --exclude-standard)" ]; then
    run git stash push -u -q -m "autopilot $RUN leftover" && log "stashed leftover changes (git stash list)"
  fi
  run git switch -q main && run git pull -q --ff-only
}

log "autopilot run $RUN: reviewer=$REVIEWER rounds=$MAX_ROUNDS merge=$AUTOPILOT_MERGE max=$MAX_TICKETS${DRY:+ DRY RUN}"
done_count=0; picked_count=0
for _ in $(seq 1 "$MAX_TICKETS"); do
  N="$(pick_ticket || true)"
  [ -n "$N" ] || { log "no eligible ai-ready ticket (open, unclaimed, dependencies closed); stopping"; break; }
  PICKED="$PICKED$N "; picked_count=$((picked_count + 1))
  log "#$N picked: $(gh issue view "$N" --json title --jq .title)"
  relabel "$N" ai-ready ai-in-progress
  note "$N" "Autopilot (run $RUN) picked this up: /feature, then $REVIEWER review and /fix for up to $MAX_ROUNDS rounds."
  clean_tree

  P="$(pr_for_issue "$N")"; line=""; result=""
  if [ -n "$P" ]; then
    log "#$N already has open PR #$P: skipping /feature, going to review"
  else
    result="$(claude_call "$N" feature "/feature $N")"
    stop_if_unavailable "$N" feature
    line="$(printf '%s\n' "$result" | grep -E '^RESULT ' | tail -1 || true)"
    P="$(printf '%s' "$line" | sed -n 's/.*pr=\([0-9]*\).*/\1/p')"
    [ -n "$P" ] || P="$(pr_for_issue "$N")"
  fi
  if [ -z "$P" ]; then
    [ -n "$DRY" ] && { log "DRY: would continue with the PR /feature opened"; continue; }
    give_up "$N" "/feature did not open a PR (${line:-no RESULT line}). Last words: $(printf '%s' "$result" | tail -3 | tr '\n' ' ')"
    clean_tree; continue
  fi
  log "#$N -> PR #$P"

  green=""
  for round in $(seq 1 "$MAX_ROUNDS"); do
    sha="$(gh pr view "$P" --json headRefOid --jq '.headRefOid[0:7]')"
    review "$N" "$P" "$round"
    v="$(verdict_for "$P" "$sha")"
    [ -n "$v" ] || { give_up "$N" "round $round: no review with a VERDICT line was posted for head $sha (reviewer=$REVIEWER)"; break; }
    read -r verdict blockers shoulds <<<"$v"
    log "#$N PR #$P round $round: $verdict blockers=$blockers shoulds=$shoulds"
    if [ "$blockers" = 0 ] && { [ "$shoulds" = 0 ] || [ "$FIX_SHOULDS" = 0 ]; }; then green=1; break; fi
    [ "$round" -lt "$MAX_ROUNDS" ] || { give_up "$N" "still $blockers BLOCKER / $shoulds SHOULD after $MAX_ROUNDS review rounds"; break; }
    claude_call "$N" "fix-$round" "/fix $P" >/dev/null; stop_if_unavailable "$N" "fix-$round"
  done
  [ -n "$green" ] || { clean_tree; continue; }

  if ! run gh pr checks "$P" --watch --fail-fast >>"$RUNLOG" 2>&1; then
    give_up "$N" "review is green but CI on PR #$P is red"; clean_tree; continue
  fi
  if [ "$AUTOPILOT_MERGE" = 1 ]; then
    owned="$(owner_only_paths "$P")"
    if [ -n "$owned" ]; then
      relabel "$N" ai-in-progress ready-to-merge
      note "$N" "Autopilot: review and CI green on PR #$P, not merged because it touches owner-only paths: $(printf '%s' "$owned" | tr '\n' ' ')"
    else
      run gh pr merge "$P" --admin --squash --delete-branch >/dev/null
      run gh issue edit "$N" --remove-label ai-in-progress >/dev/null
      note "$N" "Autopilot merged PR #$P (review green, CI green, no owner-only paths)."
      log "#$N merged PR #$P"
    fi
  else
    relabel "$N" ai-in-progress ready-to-merge
    note "$N" "Autopilot: review and CI green on PR #$P. Ready for a human to read the diff and merge."
    log "#$N ready-to-merge (PR #$P)"
  fi
  done_count=$((done_count + 1)); clean_tree
done
[ -z "$DRY" ] || log "DRY RUN: would have picked $picked_count ticket(s) in this order; a real run also stops when a ticket depends on one not merged yet"
log "run $RUN finished: $done_count ticket(s) green. Open items: gh issue list --label needs-human; gh issue list --label ready-to-merge"
