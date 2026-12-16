---
paths:
  - "app/models/**/*.rb"
  - "db/migrate/**/*.rb"
---
# Model and migration rules
- Validations live in the model and are mirrored by a DB constraint (null: false, limit, index) in the migration.
- Named scopes over ad-hoc queries. Magic numbers become constants on the model (e.g. `MAX_BODY_LENGTH = 280`) and the validation and the view both read the constant.
- No callbacks that touch other models or external services; use an explicit service object or job.
- Migrations are generated with `bin/rails generate migration`, are reversible, and never edit `db/schema.rb` by hand.
- Every model has `spec/models/<name>_spec.rb` with one example per validation and per scope.
