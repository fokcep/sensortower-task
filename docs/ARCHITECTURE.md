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
| Routes | `/up` health check; `GET /api/v1/keyword-density` (JSON); no `root` | URL → resource mapping, RESTful resources | custom verbs (add a resource instead) |
| Controller | `ApplicationController` (HTML, `allow_browser`); `Api::V1::KeywordDensitiesController < ActionController::API` | HTTP: params, status codes, redirects, flash | build queries, contain business rules, call external services |
| Model | `ReviewDataset`, `Review`, `ReviewTextNormalizer` (plain module: the matching form of review text), `ReviewSnapshot` (parses and validates the source JSON), `ReviewImport` (the focused importer: digest, replace gate, one transaction), `KeywordDensityParams` (API params object), `KeywordDensity` (counts, density, interval), `WilsonInterval` (95% Wilson score bounds, `Math` only). Queries: `Review.in_active_dataset`, `.for_app_between`, `.keyword_counts` (one aggregate statement, term bound, literal `instr` on normalized text) | validations, named scopes, domain constants | callbacks with side effects on other models or external services |
| View | `layouts/application`, mailer layouts, unused `pwa/*` | rendering (ERB + Turbo) | query the DB, contain conditionals beyond presentation |
| Stimulus | `hello_controller.js` (generator sample) | client-side behaviour | fetch data the server should render |
| Rake task | `reviews:import` in `lib/tasks/reviews.rake` | ENV (`FILE`, `REPLACE`), printed output, exit status | contain import or validation logic (that lives in `ReviewImport` / `ReviewSnapshot`) |
| Verifier | `scripts/verify_examples.py`, `scripts/test_verify_examples.py` (Python stdlib) | an independent re-implementation of the contract over the raw JSON, compared with the running API | import or share app code or queries (that would defeat the independence) |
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
SQLite (`storage/<env>.sqlite3`). One line per table. In brackets: constraints enforced in the database and mirrored by model validations, then notes after `;`. Rules after `model only:` are applied by the model writers and validations alone, so `insert_all` bypasses them.

- `review_datasets`(source_digest string(64) [not null, 64 lowercase hex characters; SHA-256 of the source file bytes], row_count integer [not null, >= 0], active boolean [not null, default false; partial unique index: at most one active row], timestamps)
- `reviews`(review_dataset_id [not null, FK], source_position integer [not null, >= 0; unique per dataset], app_id string(255) [not null, length 1..255; model only: integer IDs stored as decimal strings, string IDs trimmed, case and leading zeros kept], review_date date [not null], country string(2) [not null, GLOB '[A-Z][A-Z]'], rating integer [not null, 1..5], title / content text [not null, default ''; original text; model only: non-string values rejected], normalized_title / normalized_content text [not null, default ''; model only: character references decoded once by `CGI.unescapeHTML` (numeric, `&amp; &lt; &gt; &quot; &apos;`; others such as `&nbsp;` stay as text; the source uses only `&#39; &#34; &amp; &lt; &gt;`), NFKC, case-folded, whitespace collapsed], timestamps). Indexes: unique (review_dataset_id, source_position); (review_dataset_id, app_id, review_date).

Identical source rows are kept as separate reviews, distinguished by source_position (no stable review ID exists in the source).

## Decisions
See `docs/adr/`. Add a new ADR for any decision that would surprise a new teammate (new gem, new layer, new pattern).
