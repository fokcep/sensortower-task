---
name: review
description: Review the current branch (or a PR number) against the team checklist using the reviewer subagent, then post the findings on the PR and its linked issue when they exist. Usage - /review [pr-number]
---
Review $ARGUMENTS (a GitHub PR number) or, if empty, the current branch against `main`.

1. **Locate the code.** If a PR number is given and the repo has a GitHub remote (`gh repo view --json nameWithOwner` succeeds), run `gh pr checkout $ARGUMENTS`. Without a remote, review the current branch.
2. **Review.** Delegate to the `reviewer` subagent and relay its findings verbatim, grouped by severity (BLOCKER / SHOULD / NIT, say when a category is empty) with the one-line verdict.
3. **Risk.** Add a short "Risk" paragraph: what could break in production if this merges as-is, and what manual check the human reviewer should do.
4. **Publish** so the review lives next to the work, not only in the terminal:
   - Find the PR for the branch under review: `gh pr view --json number,url,headRefOid,body` (pass $ARGUMENTS when given). If there is no PR or no remote, see the last two bullets.
   - Write the findings, verdict and Risk paragraph to a file in the scratchpad directory. Head it `## Local review (reviewer subagent), head <short SHA>`, keep the reviewer's `VERDICT ...` line verbatim as the last line of the findings, then end with `Reviewed by <model name>, run locally by <gh api user --jq .login>. Not an approval; a human approves and merges.`
   - **Never post the same review twice**: if the newest `## Local review` comment on the PR already names the current head SHA, print the findings instead of commenting again and stop here.
   - **PR**: `gh pr comment <number> --body-file <file>`. Always a plain comment, never `gh pr review --approve` or `--request-changes`.
   - **Issue**: find the linked issue number in the PR body (`Closes #N`, `Fixes #N`, `Refs #N`) or in the ticket's `github_issue:` front matter. If found, post the same file with `gh issue comment N --body-file <file>`.
   - **Local ticket without a GitHub issue** (PR body references `tickets/NNNN-*.md` and no issue number exists): ask the human once whether to migrate the ticket. On "yes": make sure every label exists first (`gh label create <name> --force` for `ai-ready` and the ticket's other labels; `--force` here only updates an existing label), then `gh issue create --title "<front matter title>" --body-file <ticket sections Problem..Technical notes> --label <labels>`, add `github_issue: N` to the ticket front matter, add `Closes #N` to the PR body with `gh pr edit <number> --body`, commit the ticket change on the branch as `chore: link ticket NNNN to issue #N`, push the branch, then post the review on the issue as above. On "no": post on the PR only and say the issue step was skipped.
   - **Remote but no PR**: say so and leave the findings in the terminal.
   - **No remote** (local backend): append the same text as a `## Review` section at the bottom of the ticket file and commit it on the branch as `chore: review notes for ticket NNNN`.
5. **Report**: the review (as relayed), then the URLs of every comment or issue created, then one last line for scripts: `RESULT state=reviewed pr=<number or none> verdict=<APPROVE|REQUEST_CHANGES> blockers=<n> shoulds=<n>`.

Do not fix anything. Do not approve or merge; a human does that.

The `gh` commands this skill runs are in the kit's `permissions.allow`; merging and approving (`gh pr merge`, `gh pr review`) are denied by design.
