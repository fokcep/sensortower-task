# SensortowerTask – fresh Rails app, domain not built yet (Rails 8.1, Ruby 3.4, SQLite, RSpec, Hotwire)

This file is the contract between the team and any AI agent working in this repo. Read it fully before changing anything.

## What this app is
Review Performance Metrics (`module SensortowerTask`): an app analyst measures the share of app-store reviews mentioning a keyword for one app and an inclusive date range. Built ticket by ticket (issues #1–#7, see SENSORTOWER_BACKLOG.md and TICKET_PROMPTS.md).
Exists: review storage and text normalization (`ReviewDataset`, `Review`, `ReviewTextNormalizer`; data model in docs/ARCHITECTURE.md), the `reviews:import` task (`ReviewSnapshot`, `ReviewImport`) and `GET /api/v1/keyword-density` (`Api::V1::KeywordDensitiesController`, `KeywordDensityParams`, `KeywordDensity`, with a 95% Wilson interval from `WilsonInterval`). Independent check: `scripts/verify_examples.py` (Python stdlib, no app code). Planned, not built yet: the full README. No `root` route.
Not here: auth (bcrypt commented out), Active Storage, Action Text/Mailbox, Action Cable, background queue (no Solid*), Tailwind.
Stack: SQLite in `storage/*.sqlite3`, Propshaft, importmap, Turbo + Stimulus, Puma. Remote: GitHub `origin`, so tickets are issues.

## Commands (use these, nothing else)
| Purpose | Command |
|---|---|
| Full quality gate (what CI runs, incl. `bin/setup`) | `bin/ci` |
| Tests + coverage gate | `bin/rspec` |
| One test file (fast, no coverage) | `COVERAGE=false bin/rspec spec/models/post_spec.rb` |
| Lint (autocorrect safe cops) | `bin/rubocop -a` |
| Security scan | `bin/brakeman --quiet --no-pager --exit-on-warn` |
| Gem / JS audits | `bin/bundler-audit` ; `bin/importmap audit` |
| Hook self-test | `script/test_hooks.sh` |
| Set up / prepare DB | `bin/setup --skip-server` (fresh test DB in CI: `bin/rails db:create db:migrate`) |
| New migration | `bin/rails generate migration <Name>` then `bin/rails db:migrate` |
| Import the review snapshot | `FILE=reviews.json bin/rails reviews:import` (a different file needs `REPLACE=1`) |
| Verify the API against the raw data (server running) | `python3 scripts/verify_examples.py --file reviews.json [--base-url URL]` |
| Verifier tests (not in `bin/ci` yet) | `python3 -m unittest discover -s scripts -v` |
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
- `README.md` is the stock Rails placeholder apart from the confidence-interval section (#7 replaces it).
- Generator leftovers: `app/javascript/controllers/hello_controller.js`, `app/views/pwa/*` (routes commented out), stock `Dockerfile`.
- CI's test job runs `db:create db:migrate`, written when there was no `db/schema.rb`; `db:test:prepare` would now work (protected file).
- The Python verifier tests are not run by `bin/ci`; adding the step needs `config/ci.rb` (human-owned).
- `.rubocop.yml` targets Ruby 3.3 while `.ruby-version` is 3.4.13 (human-owned file).

## Style
- Ruby: rubocop-rails-omakase + rubocop-rspec/rspec_rails/factory_bot + house rules in `.rubocop.yml` (methods ≤ 15 lines, ABC ≤ 20, ≤ 4 params).
- Tests: RSpec only (no `test/`). Request specs in `spec/requests/`, system specs in `spec/system/` (Capybara + headless Chrome), `it` descriptions as sentences, assert on behaviour. Factories in `spec/factories` (FactoryBot; create the dir with the first factory).
- Frontend: server-rendered ERB + Turbo; behaviour in Stimulus controllers under `app/javascript/controllers`; plain CSS in `app/assets/stylesheets`. No Node, npm or JS bundler.
- Commits: conventional (`feat:`, `fix:`, `test:`, `refactor:`, `chore:`), one logical change per commit, `Refs #<issue>`.
- Prefer boring Rails: no new abstractions (service objects, decorators) until the same logic appears in two places.

## Journal (ai.md) – every session, every ticket
`ai.md` is the canonical AI and development journal. Append, never rewrite earlier records. Per session: the user's prompts and follow-ups verbatim, commands run with their full relevant output (long output in `<details>`), failures and fixes, decisions with reasons, ticket/PR/review references. Redact secrets and private review text. Never invent history: if output or a session is not visible to you, list it under "Missing records" for the candidate to supply. Never write the candidate's personal AI-usage reflection.

## When unsure
Ask in the issue or PR. A short question beats a confident wrong implementation.
