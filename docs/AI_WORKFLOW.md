# AI workflow for this team

## The three layers of guardrails
```
┌─────────────────────────────────────────────────────────────┐
│ 3. Context (advisory)                                       │
│    CLAUDE.md · .claude/rules/ · docs/ADRs · issue/PR        │
│    templates · reviewer agent checklist                     │
├─────────────────────────────────────────────────────────────┤
│ 2. Hooks (intercept the agent, local, seconds)              │
│    PreToolUse: deny destructive bash, protect files         │
│    PostToolUse: rubocop -a + matching test on each edit     │
│    Stop: full gate must be green before "done"              │
│    permissions.deny: secrets, generated files, gate config  │
├─────────────────────────────────────────────────────────────┤
│ 1. Hard gates (same for humans and agents, CI, minutes)     │
│    rubocop · simplecov minimums · brakeman · bundler-audit  │
│    architecture tests · pre-commit · branch protection      │
│    CODEOWNERS on gate config · human approval required      │
└─────────────────────────────────────────────────────────────┘
```
Layer 1 is the truth. Layer 2 makes layer 1 cheap by catching things in seconds instead of minutes. Layer 3 raises the hit-rate so layers 1–2 rarely fire.

## Lifecycle of a feature
1. **Idea → ticket.** Human writes the issue from the template, or runs `/ticket "<idea>"` and approves the draft. Grooming = acceptance criteria + out-of-scope. Label `ai-ready`.
2. **Ticket → PR.** Either `/feature <n>` locally (developer watches, can steer), or comment `@claude implement this` on the issue (runs in GitHub Actions, unattended). Both follow the same recipe: branch, tests first, implement, `bin/ci`, reviewer subagent, PR from template.
3. **PR → review.** CI (layer 1) + `/review <pr>` (posts the reviewer subagent findings on the PR and the linked issue) or the opt-in Claude Action. Humans review *scope and intent*; machines review *mechanics*.
4. **Review → fix.** `/fix <pr>` reads the newest review comment on the PR, fixes each BLOCKER and SHOULD in its own commit, tests first, pushes, and posts a fix report (fixed / disputed / needs human). Then `/review <pr>` again; the head SHA changed, so a fresh review is posted. Any session can run it; the PR page holds the whole loop.
5. **Merge.** One human approval, required by branch protection. The human reads the review and fix report, does the manual check named in the Risk paragraph, merges.
6. **Learn.** Anything the human reviewer had to say twice becomes a rule: a RuboCop cop, an architecture test, a hook, or a line in `.claude/rules/`. Guardrails are a ratchet.

## How to give work to the agent (what we chose and why)
| Channel | Use for | Why |
|---|---|---|
| GitHub issue + `/feature` or `@claude` | shipping features/bugs | traceable, templated, reviewable, same path for human & agent |
| `/ticket` | turning a loose request into a groomed issue | forces acceptance criteria before any code |
| `/review <pr>` then `/fix <pr>` | the review loop on an open PR | findings and fixes are PR comments, one commit per finding, auditable from the PR page |
| Direct prompt in Claude Code | exploration, questions, spikes, refactors you will watch | fast, but not shipped without going through a PR |
| Spec files in `docs/` | long-lived constraints (architecture, ADRs) | versioned, read by every session via CLAUDE.md |

## Team practices beyond guardrails
- **Small tickets (S/M only).** Agents and reviewers both degrade on large diffs. `/ticket` refuses L and proposes a split.
- **TDD as the agent's protocol.** A failing test is the only spec an agent cannot misread.
- **Reviewer agent ≠ approver.** It finds; a human decides. Keep a human in the loop on merge.
- **Humans own the gates.** CODEOWNERS on `spec/spec_helper.rb` (SimpleCov block), `.rubocop.yml`, hooks, workflows. The agent is denied edits.
- **Keep CI under 2 minutes.** Slow gates get skipped; fast gates get used.
- **Budget and observability.** Use the Actions log + PR description "What I did not do" to see where the agent struggles; feed that back into rules.
- **Weekly guardrail review.** 15 minutes: which rules fired, which review comments repeated, what to automate next.
- **Onboarding = CLAUDE.md.** If a new human cannot be productive from CLAUDE.md + docs/, neither can the agent.
