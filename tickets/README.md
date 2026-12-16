# Local tickets

Used when the repo has no GitHub remote (or you are offline). Same structure as the GitHub issue template, so a ticket can be pasted into GitHub later without changes. `/ticket` creates them, `/feature NNNN` implements them.

Lifecycle: `draft` → `ready` (a human has groomed it) → `in-review` (branch exists, Delivery section filled) → `done` (merged).

File name: `NNNN-short-slug.md`. Front matter:

```yaml
---
id: 1
title: Short imperative title
status: ready
size: S
labels: [feature, ai-ready]
created: 2026-10-14
github_issue: 12   # optional, added by /review when the ticket is migrated to a GitHub issue
---
```

Sections, in order: Problem, Acceptance criteria, Out of scope, Technical notes, then (added by /feature) Questions and Delivery, then (added by /review when there is no remote) Review.
