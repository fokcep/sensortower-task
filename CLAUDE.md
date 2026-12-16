# APP_NAME – ONE_LINE_DESCRIPTION (Rails X.Y, Ruby X.Y, DB, RSpec, Hotwire)

This file is the contract between the team and any AI agent working in this repo. Read it fully before changing anything.

## What this app is
<!-- 3–5 lines: main resources, who uses it, what is explicitly NOT here yet (auth, payments...). -->

## Commands (use these, nothing else)
| Purpose | Command |
|---|---|
| Full quality gate (what CI runs) | `bin/ci` |
| Tests + coverage gate | `bin/rspec` |
| One test file (fast, no coverage) | `COVERAGE=false bin/rspec spec/models/post_spec.rb` |
| Lint (autocorrect safe cops) | `bin/rubocop -a` |
| Security scan | `bin/brakeman --quiet --no-pager` |
| New migration | `bin/rails generate migration <Name>` then `bin/rails db:migrate` |
| Dev server | `bin/dev` |

## Definition of done (every change, no exceptions)
See docs/DEFINITION_OF_DONE.md. Short version: ticket scope only, tests first, `bin/ci` green, coverage ≥ 95% line / 80% branch, reviewer subagent run, PR template filled in honestly.

## Architecture rules (enforced by spec/architecture/conventions_spec.rb)
See docs/ARCHITECTURE.md. Thin controllers, queries in model scopes, no DB access from views, strong params everywhere, every model and controller has a test file. Path-specific rules are in `.claude/rules/`.

## Hard boundaries (enforced by hooks in .claude/settings.json – do not try to work around them)
- Never edit `db/schema.rb`, `Gemfile.lock`, secrets, `spec/spec_helper.rb` (SimpleCov block), `.rubocop.yml`, CI workflows or the hooks themselves.
- Never force-push, reset --hard, push to `main`, drop/reset the database, or install gems globally.
- A new gem is allowed when the ticket names it: `bundle add <gem>` in its own `chore: add <gem>` commit, then `bin/bundler-audit`. List it under "New dependencies" in the PR with why and what else was considered. Gemfile changes need an owner's approval (CODEOWNERS), so the human decision happens at review, where the diff is visible.
- Never delete or weaken a test to make the suite pass. If a test is wrong, say so in the PR and let a human decide.
- You cannot finish a task while `bin/rubocop`, `bin/rspec` or `bin/brakeman` is red (Stop hook).

## How work arrives
Work is a ticket with acceptance criteria. With a GitHub remote it is an issue labelled `ai-ready` (template: .github/ISSUE_TEMPLATE/feature.yml); without one it is a file in `tickets/` (see tickets/README.md). The skills detect which backend applies. Implement with `/feature <number>`. A loose idea becomes a ticket with `/ticket <idea>`. If the ticket is ambiguous, ask (issue comment or a `## Questions` section in the ticket file) and stop; do not guess.

## Known debt (do not fix opportunistically; needs its own ticket)
<!-- Existing projects: list the things the agent will be tempted to "improve". -->

## Style
- Ruby: rubocop-rails-omakase + house rules in `.rubocop.yml` (methods ≤ 15 lines, ≤ 4 params).
- Tests: RSpec, request specs over controller specs, `it` descriptions as sentences, assert on behaviour. Factories in `spec/factories` (FactoryBot).
- Commits: conventional (`feat:`, `fix:`, `test:`, `refactor:`, `chore:`), one logical change per commit, `Refs #<issue>`.
- Prefer boring Rails: no new abstractions (service objects, decorators) until the same logic appears in two places.

## When unsure
Ask in the issue or PR. A short question beats a confident wrong implementation.
