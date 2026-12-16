# Architecture

APP_NAME is deliberately boring Rails. The rules below exist so that code written by five different people (or agents) looks like it was written by one. Most of them are **executable**: `spec/architecture/conventions_spec.rb`, `.rubocop.yml`, Brakeman, and the Claude hooks fail when they are broken.

## Layers
```
request → routes → controller (thin) → model (validations, scopes) → DB
                        ↓
                      view (render only)
```
| Layer | Owns | Must not |
|---|---|---|
| Controller | HTTP: params, status codes, redirects, flash | build queries, contain business rules, call external services |
| Model | validations, named scopes, domain constants | callbacks with side effects on other models or external services |
| View | rendering | query the DB, contain conditionals beyond presentation |
| (later) Service object | one multi-model operation | be introduced before the same logic appears twice |

## Rules and where they are enforced
| Rule | Enforced by |
|---|---|
| No queries in views | `ConventionsTest#views never query the database` |
| No `where/joins/includes` in controllers; use scopes | `ConventionsTest#controllers do not build queries` |
| Strong params only | `ConventionsTest`, Brakeman |
| Every model/controller has a test file | `ConventionsTest` + `post-edit.sh` hook |
| No raw SQL interpolation | `ConventionsTest`, Brakeman |
| No secrets in source | `ConventionsTest`, permission deny list |
| Methods ≤ 15 lines, ABC ≤ 20, ≤ 4 params | `.rubocop.yml` |
| No `update_column`/`update_all`, no `puts`, no debuggers | `.rubocop.yml`, `.githooks/pre-commit` |
| Validation ⇔ DB constraint | human review (reviewer agent checklist) |
| Migrations reversible, schema.rb never hand-edited | `Rails/ReversibleMigration`, `guard-edit.sh`, pre-commit |
| Coverage ≥ 95% line / 80% branch, ≥ 80% per file | `spec/spec_helper.rb` (SimpleCov block) (fails `bin/rspec`) |

## Data model
<!-- one line per table: name(columns with constraints) -->

## Decisions
See `docs/adr/`. Add a new ADR for any decision that would surprise a new teammate (new gem, new layer, new pattern).
