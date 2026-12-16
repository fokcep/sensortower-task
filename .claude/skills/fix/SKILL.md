---
name: fix
description: Apply the findings of a review (Claude /review, an external model via script/review-external.sh, or a human) to an open PR (or the current branch), one commit per finding, tests first, then report on the PR what was fixed and what was disputed. Mirror of /review; needs no memory of the session that reviewed. Usage - /fix <pr-number> [finding ids, e.g. "SHOULD 2, NIT 1"]
---
Apply review findings to PR $ARGUMENTS. The first word of $ARGUMENTS is the PR number (or empty for the current branch); anything after it is an optional list of finding ids to restrict to.

1. **Check out.** With a GitHub remote (`gh repo view --json nameWithOwner` succeeds): `gh pr checkout <number>`, then `git pull` so the branch is at the PR head. Without a remote: stay on the current branch. Never work on `main`.
2. **Read the review.** In this order, newest first:
   - the newest comment headed `## Local review` or `## External review` on the PR (`gh pr view <number> --json comments`); if both exist, take findings from both and say which review each came from,
   - review comments left by humans (`gh pr view <number> --json reviews,comments`),
   - without a remote: the `## Review` section at the bottom of the ticket file.
   Extract the numbered findings with their severity. If finding ids were given, keep only those; otherwise keep every BLOCKER and SHOULD, and NITs only when the fix is a one-liner. If no review is found, say so and stop; do not invent findings.
3. **Plan.** One line per finding: what changes, which spec proves it. Show the plan, then proceed without waiting.
4. **Fix, one commit per finding.** For each finding: if it changes behaviour, write or adjust the spec first and watch it fail; make the smallest change; run the matching spec (`COVERAGE=false bin/rspec <spec>`); commit as `fix: <summary> (review <SEVERITY> <n>)` or `test:`/`refactor:` as appropriate, with `Refs #<issue>` when the PR body names one. A finding you believe is wrong is **disputed**: change nothing, record the reason. A finding that needs a gem, a migration, a protected file, or a product decision is **needs human**: change nothing, record what is needed.
5. **Gate.** `bin/ci` must be green. Never weaken or delete a test, never touch the hard-boundary files in CLAUDE.md, never rewrite history. Scope is the findings and nothing else; no "while I was here" changes.
6. **Push** the branch (`git push`). Never to `main`.
7. **Report on the PR.** One comment headed `## Fix report (/fix), head <short SHA>` with a table: finding | status (fixed / disputed / needs human) | commit or reason. End with `Not an approval; run /review <number> for a fresh review.` Post with `gh pr comment <number> --body-file <file>`. Without a remote, append the same text as a `## Fixes` section to the ticket file and commit it as `chore: fix report for ticket NNNN`.
8. **Hand back.** Say: the new head SHA, how many findings were fixed, disputed, and left for a human, and that `/review <number>` will post a fresh review because the head changed. End with one machine-readable line: `RESULT state=fixed pr=<number> fixed=<n> disputed=<n> needs_human=<n>` or `RESULT state=no-review pr=<number>`.

The `gh` commands this skill runs are in the kit's `permissions.allow`; merging and approving (`gh pr merge`, `gh pr review`) are denied by design.
