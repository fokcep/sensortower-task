---
paths:
  - "spec/**/*.rb"
---
# Test rules
- RSpec only. One behaviour per test, named as a sentence: `it "rejects a body longer than 280 characters"`.
- Assert on outcomes a user would notice (status, redirect, persisted value, rendered text), not on implementation details.
- Never delete or weaken an existing assertion to make a test pass; fix the code or ask.
- Factories are shared: add traits rather than changing defaults other specs rely on.
- Coverage gate is 95% line / 80% branch (`spec/spec_helper.rb` (SimpleCov block)). Do not add files to its filter list.
