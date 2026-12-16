---
name: backlog
description: Turn BACKLOG.md (one idea per line, in priority order) into groomed tickets in one go, without a confirmation per ticket, so script/autopilot.sh can work through them. Creates GitHub issues when the repo has a remote, files in tickets/ otherwise. Usage - /backlog [path, default BACKLOG.md]
---
Create tickets for every open line in ${ARGUMENTS:-BACKLOG.md}.

1. **Read the file.** Every line starting with `- ` is one ticket idea, written like a `/ticket` argument (what the user needs, not how); their order in the file is the priority (`priority:<n>` = the bullet's position, counting every bullet including done and parked ones, so numbers stay stable across runs). Everything else (headings, paragraphs, other bullets without the `- ` form) is context for drafting, not a ticket; read any file it links to. A bullet may end with `(depends: previous)` for the bullet above it, or `(depends: #<issue>)`. Bullets already ending in `#<number>` or `tickets/NNNN` were created by an earlier run: skip them. Bullets starting with `- x ` are parked: skip them. If the file is missing or has no open bullets, say so and stop.
2. **Backend**: `gh repo view --json nameWithOwner` succeeds → GitHub, otherwise local `tickets/` (see tickets/README.md). Read CLAUDE.md and docs/ARCHITECTURE.md once so every ticket fits the design.
3. **Draft every ticket** exactly as `/ticket` does: Problem, Acceptance criteria (Given/When/Then, each testable), Out of scope, Technical notes (files touched, migration yes/no, any gem named with the built-in alternative), Size. A line that sizes L is split into S/M tickets here, the later ones depending on the earlier. Keep the drafts in memory; print a one-line summary per ticket as you go (`3. S  Devise login with one seeded user`).
4. **Create them all, in order, without asking.** This is the one difference from `/ticket`: the human groomed the backlog file, not each draft; they review the created tickets on GitHub afterwards.
   - GitHub: make sure the labels exist (`gh label create ai-ready --force`, `gh label create "priority:<n>" --color BFD4F2 --force` for the priority `n` of each ticket). Then `gh issue create --title "<title>" --body-file <file> --label ai-ready --label "priority:<n>"`. When a ticket depends on another, the body's Technical notes end with a line `Depends on #<number>` (use the number just created when the dependency is from this run).
   - local: write `tickets/NNNN-<slug>.md` with the front matter from tickets/README.md plus `priority: <n>` and, when applicable, `depends: <NNNN>`; `status: ready`.
5. **Mark the file.** Rewrite each created line with ` #<number>` (or ` tickets/NNNN`) appended, so a rerun of /backlog is idempotent. Commit the file on the current branch as `chore: backlog -> tickets` (GitHub: commit only; local: the ticket files go in the same commit).
6. **Report** a table: rank, reference, size, title, depends. Say what to run next: `script/autopilot.sh` or `/feature <first>`.

End with one machine-readable line: `RESULT created=<n> skipped=<n> split=<n>`.
Do not implement anything. Do not edit existing issues or tickets.
