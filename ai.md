# Review Performance Metrics — setup and AI journal

## Start the project

On macOS or Linux, run the kit from your terminal. The destination must be empty. The kit needs Ruby, Rails, Bundler, Git and jq. For the private GitHub repository, authenticate gh first.

~~~sh
gh auth status
set -o pipefail
~/Development/rails-guardrails-kit/new-app.sh ~/Development/sensortower-task --private 2>&1 | tee "$HOME/Development/sensortower-setup.log"
~~~

The kit defaults to SQLite. With an authenticated gh CLI it creates and pushes the private repository and configures the available GitHub protections. If you want local ticket files instead, use --no-github in place of --private when creating the app. The /ticket skill chooses GitHub when gh can resolve the repository and tickets/ otherwise.

Copy the downloaded files into the new project. These commands assume they are in Downloads.

~~~sh
cp "$HOME/Downloads/ai.md" "$HOME/Development/sensortower-task/ai.md"
cp "$HOME/Downloads/TICKET_PROMPTS.md" "$HOME/Development/sensortower-task/TICKET_PROMPTS.md"
cp "$HOME/Downloads/reviews.json" "$HOME/Development/sensortower-task/reviews.json"
cp "$HOME/Downloads/Take-home Task_Review Performance Metrics.pdf" "$HOME/Development/sensortower-task/"
cd "$HOME/Development/sensortower-task"
claude
~~~

Paste the kickoff message below in Claude Code.

## Initial kickoff message

~~~text
This fresh Rails repository has the guardrails kit installed. Read ai.md, TICKET_PROMPTS.md and the task brief. Inspect the actual scaffold and profile reviews.json without printing review bodies. Keep changes small, tested and consistent with the kit.

Adapt the context layer only. Update the What this app is, Commands, Known debt and Style sections of CLAUDE.md to describe what exists and the planned review analytics product. Keep the other sections and keep the file under 80 lines. Update the existing data model and layer table in docs/ARCHITECTURE.md without claiming that planned features already exist.

Do not edit .claude/settings.json, .claude/hooks/, .githooks/, .github/workflows/, spec/spec_helper.rb, spec/rails_helper.rb or .rubocop.yml. Check the hook commands, run script/test_hooks.sh and bin/ci, and report the actual results. List any suggested changes to protected files for me to review.

Append this exact user message and the commands and results from this session to ai.md. Preserve the earlier records. Keep full check output, including failures and fixes, with secrets removed. If you cannot see an earlier terminal or session log, tell me what to supply. Do not write my personal reflection.

Commit only the context documentation and the factual journal update on main as chore: project context for sensortower-task. Do not push or implement features. Summarise in 10 lines.
~~~

Review the context commit and gate results. The setup output is in sensortower-setup.log. Check it for secrets, then supply the relevant complete output to Claude and ask it to append the log to ai.md. Claude cannot see commands run in another terminal unless you provide them. Do not include credentials or private review text.

## Create tickets

Use the messages in TICKET_PROMPTS.md one at a time with /ticket. Review each draft and approve it when the scope and acceptance criteria are correct. The first ticket establishes the journal workflow. Create all tickets, then implement them in order with /feature using the references returned by the skill.

Keep the exact messages you sent and the actual ticket references in this journal. The /ticket skill may not write ai.md itself. Copy the visible messages and results or ask Claude to append them while they are still in the session. Preserve the file when moving to a new session. Before leaving the ticketing session, ask Claude to append the exact visible ticket requests, confirmations and created references to ai.md.

Review and commit ai.md and TICKET_PROMPTS.md on main before starting feature branches. Check whether the supplied data may be stored in the private repository. Keep it local if sharing is restricted and document how to supply it. If a GitHub remote exists, sync main after the approved commits when repository permissions allow. The feature skill checks for unpushed commits on main.

## Journal rules

Record actual user prompts and follow-up messages verbatim, including kickoff, /ticket, /feature, /review and /fix messages. Record the commands run, full check output, failures, fixes, decisions, review findings and resulting references. Use collapsible Markdown details for long output. Preserve the applicable repository skill and rule text once per version in a collapsed appendix. Redact secrets and private data. Mark any unavailable material as unavailable.

The logging ticket adds instructions for future sessions and reconciles the records already available. Claude cannot recover a conversation or terminal output it cannot access. Supply the actual text when needed. Before submission, write the personal explanation of how you used AI in your own words in this file. Include what you delegated, what you checked, decisions you made and what you would change. Never attribute invented actions to the candidate.

## Earlier session report

The following report was present in the earlier file. Its implementation and test results have not been verified in this workspace. Check the actual project and record fresh results.

1. Profiled the dataset (field types, iOS/Android id formats, HTML entities, duplicates, date range, rating distribution) before designing anything.
2. Scaffolded a Rails 8.1 API-only app with PostgreSQL and RSpec.
3. Implemented the normalizer, model, importer, metric service, params validator, serializer, controllers and rake task.
4. Wrote 68 RSpec examples covering the normalizer, model, importer (idempotency, invalid rows, rollback), Wilson interval, params validation, metric semantics, the query budget, and request-level contracts.
5. Ran RuboCop, Brakeman and bundler-audit. In response to Brakeman it:
   - replaced string-built SQL fragments with Arel nodes (they were sanitized, but flagged);
   - upgraded Ruby 3.3.2 → 3.4.13 (critical CVE reported for 3.3.2).
6. Checked six example queries against an independent Python implementation over the raw JSON; all counts matched.
7. Mistakes it caught in its own work: a README example with numbers that had not been computed (replaced with real API output), and a wrong app count (74 → 88) in the dev log.

## Session 2026-12-16 — Claude Code (Opus 5.5): context layer and ticket creation

Recorded by Claude from what is visible in this session. Not reconciled by the candidate yet.

### Message 1 (actual kickoff message sent; differs from the proposed "Initial kickoff message" above)

~~~text
This repo just received a guardrails kit (.claude/, docs/, script/, CLAUDE.md). Adapt the
CONTEXT layer only. Do not edit .claude/settings.json, .claude/hooks/, .githooks/,
.github/workflows/, spec/spec_helper.rb or .rubocop.yml; propose changes to those in a list
at the end and I will apply them.

1. Read the codebase (Gemfile, config, app/, test/ or spec/) and rewrite CLAUDE.md so that the
   "What this app is", "Commands", "Known debt" and "Style" sections are true for this repo.
   Keep every other section. Keep it under 80 lines.
2. Update docs/ARCHITECTURE.md "Data model" and the layer table for what actually exists.
3. Check that the commands referenced in .claude/hooks/post-edit.sh and stop-gate.sh exist here
   (test runner, linter, security scanner). If not, tell me the exact one-line edits needed.
4. Run script/test_hooks.sh and bin/ci (or the equivalent) and report what is red.
5. Commit the doc changes on main as `chore: project context for <app name>` (commit only; I
   push). Do not implement any feature. Summarise in 10 lines.
~~~

Results (this message did not ask for a journal entry; recorded here afterwards):

- Found a bare `rails new` app: Rails 8.1.4.1, Ruby 3.4.13, SQLite, Propshaft, importmap, Turbo, Stimulus, RSpec. No models, migrations, `db/schema.rb` or root route. GitHub remote `origin`.
- Hook commands checked: `bin/rubocop`, `bin/rspec`, `bin/brakeman` exist; `jq` installed; `git config core.hooksPath` = `.githooks`. No edits needed.
- `script/test_hooks.sh`: `hook self-test: 41 passed, 0 failed`.
- `bin/ci`: all steps passed (`✅ Continuous Integration passed in 8.89s`). Visible tail: Importmap audit "No vulnerable packages found"; Brakeman 0 warnings, 0 errors; RSpec `7 examples, 0 failures`, line coverage 6/6 (100.00%); seeds passed. The earlier step output (setup, RuboCop, hook self-test, bundler-audit) was not captured in this session (only the last 60 lines were read). Rerun `bin/ci` to record it in full.
- Commit `5249a0d chore: project context for SensortowerTask` (CLAUDE.md, docs/ARCHITECTURE.md). Not pushed.
- Proposed protected-file change: `.rubocop.yml` `TargetRubyVersion: 3.3` → `3.4`. Not applied.
- No dataset profiling was done in that session. `reviews.json` and the task PDF are not present in the repository directory.

### Message 2 (ticket creation)

~~~text
Read TICKET_PROMPTS.md and use Drafts 1–7 to create
SENSORTOWER_BACKLOG.md.

Create exactly one backlog bullet per draft, in draft order.
Link TICKET_PROMPTS.md as context for acceptance criteria,
technical notes and scope.

Mark tickets 2–7 with (depends: previous).

Then invoke /backlog SENSORTOWER_BACKLOG.md to create all seven
tickets. Use the configured GitHub or local ticket backend.

Do not implement any features yet. Record this prompt, the
created ticket references and the results in ai.md.

Report the ticket numbers and dependency order.
~~~

What was done:

- Wrote `SENSORTOWER_BACKLOG.md`: seven bullets in draft order, linking TICKET_PROMPTS.md, bullets 2–7 ending in `(depends: previous)`.
- Ran `/backlog SENSORTOWER_BACKLOG.md`. Backend: GitHub (`gh repo view --json nameWithOwner` → `fokcep/sensortower-task`). No existing issues.
- Issue bodies were drafted from Drafts 1–7 with details from the reference contracts added to the technical notes. Labels: `ai-ready`, `priority:1` … `priority:7`.
- First `gh issue create` loop failed with `title can't be blank` (zsh arrays are 1-indexed). No issue was created; the loop was fixed and rerun.
- Each dependency line used the number actually returned for the previous issue. Verified afterwards with `gh issue view`: #2 → `Depends on #1` … #7 → `Depends on #6`.
- Check run while drafting: Wilson 95% bounds for 5/232 with z = 1.959963984540054 compute to 0.924 and 4.945 (Python stdlib), consistent with Draft 5.
- Marked each backlog bullet with its issue number and committed `959e573 chore: backlog -> tickets` on main (not pushed).
- ai.md and TICKET_PROMPTS.md remain uncommitted for the candidate to review.

Created tickets (dependency order):

| Rank | Issue | Size | Title | Depends on |
|---|---|---|---|---|
| 1 | [#1](https://github.com/fokcep/sensortower-task/issues/1) | S | Establish the AI and development journal | — |
| 2 | [#2](https://github.com/fokcep/sensortower-task/issues/2) | M | Store and normalize reviews | #1 |
| 3 | [#3](https://github.com/fokcep/sensortower-task/issues/3) | M | Import a review snapshot safely | #2 |
| 4 | [#4](https://github.com/fokcep/sensortower-task/issues/4) | M | Query keyword density | #3 |
| 5 | [#5](https://github.com/fokcep/sensortower-task/issues/5) | S | Add a Wilson confidence interval | #4 |
| 6 | [#6](https://github.com/fokcep/sensortower-task/issues/6) | S | Verify the supplied examples independently | #5 |
| 7 | [#7](https://github.com/fokcep/sensortower-task/issues/7) | S | Document and reconcile the submission | #6 |

`/backlog` result line: `RESULT created=7 skipped=0 split=0`

Unavailable to Claude in this session, for the candidate to supply: `sensortower-setup.log` (kit setup output), and any terminal commands run outside this session.
