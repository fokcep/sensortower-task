# 3. Work enters through GitHub issues, not ad-hoc prompts
Date: 2026-10-14 · Status: Accepted

## Context
Three ways to hand work to an agent were considered: (a) direct chat prompts, (b) spec files in the repo, (c) GitHub issues. Prompts are invisible to the team and unrepeatable. Spec files are versioned but disconnected from PRs and review. Issues are visible, linkable from commits/PRs, templated, and already where humans plan.

## Decision
- A unit of work is a GitHub issue created from `.github/ISSUE_TEMPLATE/feature.yml` (acceptance criteria + out-of-scope), labelled `ai-ready` once a human has groomed it.
- Locally: `/feature <n>` implements it (branch, TDD, gate, reviewer, PR). In GitHub: `@claude` on the issue triggers the same via `claude-code-action`.
- Loose ideas go through `/ticket <idea>` which produces a draft issue for a human to approve.
- Specs that outlive one ticket (architecture, decisions) live in `docs/` and are referenced from CLAUDE.md.

## Without GitHub
When the repo has no GitHub remote, the same workflow runs against `tickets/NNNN-slug.md` files with the identical structure. The skills detect the backend with `gh repo view`. Tickets can be pasted into GitHub unchanged when the repo is pushed. The trade-off is that review happens on a local branch (`/review`, `git diff main...HEAD`) and there is no automated PR review or `@claude` trigger.

## Consequences
Every AI change traces to an issue and PR. Grooming becomes the team's main lever on quality. Chat prompts remain fine for exploration and questions, not for shipping.
