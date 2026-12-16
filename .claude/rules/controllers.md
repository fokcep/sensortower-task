---
paths:
  - "app/controllers/**/*.rb"
---
# Controller rules
- Keep actions to the seven RESTful actions. A new verb means a new resource/controller, not a custom action.
- No query building (`where`, `joins`, `includes`) in controllers: add a named scope on the model.
- Mass assignment goes through `params.expect(...)` only.
- Respond with the right status: `:unprocessable_content` on validation failure, `:see_other` after update/destroy.
- Every controller has `spec/requests/<name>_spec.rb` (request spec) covering success and failure paths.
