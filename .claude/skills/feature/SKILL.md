---
name: feature
description: Implement a ticket end-to-end on a feature branch using TDD, then hand it over for review. Works with a GitHub issue number or a local ticket (tickets/NNNN-*.md). Usage - /feature <issue-number | NNNN>
---
Implement ticket $ARGUMENTS for this Rails app. Follow this exact sequence; do not skip steps.

1. **Read the ticket**. If `tickets/$ARGUMENTS-*.md` exists (zero-padded, e.g. `tickets/0001-*.md`), read it; that is the local backend. Otherwise run `gh issue view $ARGUMENTS --json title,body,labels,comments`. Read the comments: if an earlier attempt posted a `## Question from the agent` and a human answered below it, that answer is part of the ticket now; if the question is still unanswered, stop with `RESULT state=question` without asking again. Extract the acceptance criteria. If any criterion is ambiguous or there are no acceptance criteria, stop and ask (GitHub: `gh issue comment`; local: append a `## Questions` section to the ticket file) instead of guessing.
2. **Branch**: `git switch main && git fetch`. With a remote, run `git status -sb`: if main is **ahead** of origin/main, stop and tell the human "main has unpushed commits; run git push first" (you may not push main; a branch cut from unpushed main gets squash-merged with those commits and local main then conflicts). If main is behind, `git pull --ff-only`. If a branch `feat/$ARGUMENTS-*` already exists from an earlier attempt: when it has no commits beyond main (`git log main..<branch>` is empty), delete it with `git branch -D` and start over; otherwise `git switch` to it, read its log and diff, and continue from there. Then `git switch -c feat/$ARGUMENTS-<short-slug>`.
3. **Plan**: list the files you will touch and the tests you will write, one line each. Keep the plan to the ticket scope.
4. **Tests first**: write failing tests that encode each acceptance criterion (model spec, request spec, and system spec where the UI changes). Run them and confirm they fail for the right reason.
5. **Implement** the smallest change that makes them pass, respecting `.claude/rules/` and docs/ARCHITECTURE.md. Run `bin/rspec` after each file.
   - A gem named in the ticket: `bundle add <gem>` first, in its own `chore: add <gem>` commit, then `bin/bundler-audit`. A gem the ticket did not name: stop and ask; do not add it.
   - Test helpers a gem provides (e.g. `Devise::Test::IntegrationHelpers`) go in `spec/support/<gem>.rb`, which rails_helper auto-loads. Never edit `spec/rails_helper.rb` or `spec/spec_helper.rb`.
6. **Gate**: run `bin/ci`. Everything must be green. Never edit `spec/spec_helper.rb`, `.rubocop.yml`, or delete/weaken tests to get there.
7. **Self-review**: invoke the `reviewer` subagent on the diff. Fix every BLOCKER and SHOULD.
8. **Commit** in small, conventional commits (`feat:`, `test:`, `refactor:`) referencing the ticket (`Refs #$ARGUMENTS` or `Refs tickets/$ARGUMENTS`).
9. **Hand over**:
   - GitHub: `gh pr create --fill` using .github/PULL_REQUEST_TEMPLATE.md. Fill every section honestly.
   - local: fill the same PR template into a `## Delivery` section at the bottom of the ticket file, set `status: in-review`, and commit it on the branch. The human reviews with `git diff main...HEAD` or `/review`, then merges with `git merge --no-ff feat/...` and sets `status: done`.

Report back: branch name, PR URL or ticket path, test count before/after, coverage figure, and any open questions for the human reviewer.
End with one machine-readable line, nothing after it: `RESULT state=pr-open pr=<number>` (GitHub), `RESULT state=delivered ticket=<NNNN>` (local), `RESULT state=question` (you stopped to ask), or `RESULT state=blocked reason=<few words>` (a hook, a denied command or a red gate you could not fix).
