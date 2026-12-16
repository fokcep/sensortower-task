# Definition of Done

A change is done when **all** of the following are true. CI and the Claude Stop hook check the mechanical ones; the PR template asks the author to attest to the rest.

## Mechanical (machine-checked)
- [ ] `bin/ci` is green: RuboCop, hook self-test, bundler-audit, importmap audit, Brakeman, tests, seeds.
- [ ] Coverage ≥ 95% line / 80% branch overall, ≥ 80% per file (`spec/spec_helper.rb` (SimpleCov block)).
- [ ] Architecture conventions pass (`spec/architecture`).
- [ ] No debugger statements, no schema.rb edits without a migration (pre-commit).

## Scope (human-checked, reviewer agent assists)
- [ ] Implements exactly the acceptance criteria of the linked issue, nothing more.
- [ ] Anything out of scope that was noticed is listed in the PR under "Follow-ups", not implemented.
- [ ] No test was deleted or weakened. If a test was changed, the PR explains why.

## Quality
- [ ] Tests were written before the implementation and each acceptance criterion maps to at least one test.
- [ ] New validations have matching DB constraints.
- [ ] Reviewer subagent was run; all BLOCKER/SHOULD findings resolved or explicitly disputed in the PR.
- [ ] If a new pattern/gem/layer was introduced, an ADR exists in `docs/adr/`, and every new gem is listed under "New dependencies" in the PR.

## Review
- [ ] One human approval (CODEOWNERS). AI review is advisory, never the approver.
