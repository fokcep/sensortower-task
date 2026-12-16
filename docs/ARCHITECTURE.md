# Architecture

SensortowerTask is deliberately boring Rails. The rules below exist so that code written by five different people (or agents) looks like it was written by one. Most of them are **executable**: `spec/architecture/conventions_spec.rb`, `.rubocop.yml`, Brakeman, and the Claude hooks fail when they are broken.

## Layers
```
request → routes → controller (thin) → model (validations, scopes) → DB
                        ↓
                      view (render only)
```
| Layer | Exists today | Owns | Must not |
|---|---|---|---|
| Routes | `/up` health check only, no `root` | URL → resource mapping, RESTful resources | custom verbs (add a resource instead) |
| Controller | `ApplicationController` only | HTTP: params, status codes, redirects, flash | build queries, contain business rules, call external services |
| Model | `ApplicationRecord` only | validations, named scopes, domain constants | callbacks with side effects on other models or external services |
| View | `layouts/application`, mailer layouts, unused `pwa/*` | rendering (ERB + Turbo) | query the DB, contain conditionals beyond presentation |
| Stimulus | `hello_controller.js` (generator sample) | client-side behaviour | fetch data the server should render |
| Job / Mailer | `ApplicationJob`, `ApplicationMailer` (default async adapter, no queue backend) | work outside the request | be added without a ticket naming the need |
| (later) Service object | none | one multi-model operation | be introduced before the same logic appears twice |

## Rules and where they are enforced
| Rule | Enforced by |
|---|---|
| No queries in views | `conventions_spec.rb` "views never query the database" |
| No `where/joins/includes` in controllers; use scopes | `conventions_spec.rb` "controllers do not build queries…" |
| Strong params only | `conventions_spec.rb`, Brakeman |
| Every model/controller has a test file | `conventions_spec.rb` + `post-edit.sh` hook |
| No raw SQL interpolation | `conventions_spec.rb`, Brakeman |
| No secrets in source | `conventions_spec.rb`, permission deny list |
| Methods ≤ 15 lines, ABC ≤ 20, ≤ 4 params | `.rubocop.yml` |
| No `update_column`/`update_all`, no `puts`, no debuggers | `.rubocop.yml`, `.githooks/pre-commit` |
| Validation ⇔ DB constraint | human review (reviewer agent checklist) |
| Migrations reversible, schema.rb never hand-edited | `Rails/ReversibleMigration`, `guard-edit.sh`, pre-commit |
| Coverage ≥ 95% line / 80% branch, ≥ 80% per file | `spec/spec_helper.rb` (SimpleCov block) (fails `bin/rspec`) |

## Data model
No tables yet: no migrations and no `db/schema.rb` (SQLite, `storage/<env>.sqlite3`).
<!-- When the first migration lands, one line per table: name(columns with constraints) -->

## Decisions
See `docs/adr/`. Add a new ADR for any decision that would surprise a new teammate (new gem, new layer, new pattern).
