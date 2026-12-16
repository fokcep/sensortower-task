# SensortowerTask – fresh Rails app, domain not built yet (Rails 8.1, Ruby 3.4, SQLite, RSpec, Hotwire)

This file is the contract between the team and any AI agent working in this repo. Read it fully before changing anything.

## What this app is
A freshly generated Rails 8.1 app (`module SensortowerTask`) with the guardrails kit on top. No domain code yet:
no models, no migrations, no `db/schema.rb`, only the `/up` health route and no `root`. The first ticket defines the domain;
update this section and the docs/ARCHITECTURE.md data model when it lands.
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
- `README.md` is the stock Rails placeholder.
- Generator leftovers: `app/javascript/controllers/hello_controller.js`, `app/views/pwa/*` (routes commented out), stock `Dockerfile`.
- No `db/schema.rb` until the first migration; CI therefore runs `db:create db:migrate`, not `db:test:prepare`.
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
