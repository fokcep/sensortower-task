---
name: ticket
description: Turn a loose feature request into a well-formed ticket with acceptance criteria and explicit non-goals, ready for /feature. Creates a GitHub issue when the repo has a GitHub remote, otherwise a local file in tickets/. Usage - /ticket <one-line request>
---
Turn this request into a ticket: "$ARGUMENTS"

1. Read CLAUDE.md and docs/ARCHITECTURE.md so the ticket fits the existing design.
2. Decide the backend: run `gh repo view --json nameWithOwner`. If it succeeds, the backend is **GitHub**. If it fails (no remote, not logged in), the backend is **local** (`tickets/` directory, see tickets/README.md). Say which one you are using.
3. Draft the ticket with exactly these sections (same as .github/ISSUE_TEMPLATE/feature.yml):
   - **Problem** (one paragraph, user perspective)
   - **Acceptance criteria** as Given/When/Then bullets, each independently testable
   - **Out of scope** (explicit non-goals, so the implementer does not expand scope)
   - **Technical notes** (which models/controllers/views are touched, migration yes/no, any new gem the implementer will add: name it, say why, and name the built-in alternative if one exists, e.g. Rails 8 `bin/rails generate authentication` versus Devise, so the human can choose before approving the ticket)
   - **Size**: S (<1h), M (half day), L (needs splitting; propose the split)
4. If the request is L, split it into S/M tickets and draft each.
5. Show the draft(s) and ask for confirmation. Only after a "yes":
   - GitHub: `gh issue create --title "<title>" --body "<body>" --label ai-ready`
   - local: write `tickets/NNNN-<slug>.md` where NNNN is the next number (`ls tickets/*.md`), with the front matter shown in tickets/README.md and `status: ready`.
6. Reply with the ticket reference (`#<number>` or `tickets/NNNN-<slug>.md`) and the exact `/feature` command to run next.
