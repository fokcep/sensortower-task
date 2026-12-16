# 2. Guardrails are executable, not prose
Date: 2026-10-14 · Status: Accepted

## Context
Instructions in a prompt or CLAUDE.md are advisory: a model can ignore, forget, or misread them, and a human cannot tell whether they were followed. Prompt quality was last year's lever; output quality now depends on what the environment refuses to accept.

## Decision
Every rule we care about exists in one of three forms, in order of preference:
1. **Hard gate** – fails a command: RuboCop, SimpleCov minimums, Brakeman, architecture tests, CI, branch protection.
2. **Hook** – intercepts the agent's tool calls before/after they happen (`.claude/settings.json`): deny list, destructive-command guard, protected files, per-file lint+test, Stop gate.
3. **Context** – CLAUDE.md, `.claude/rules/`, ADRs, issue/PR templates. Used for rules that cannot be mechanised (intent, scope, taste).

Gate configuration (`spec/spec_helper.rb` (SimpleCov block), `.rubocop.yml`, hooks, workflows) is owned by humans via CODEOWNERS and is denied to the agent.

## Consequences
Agents get fast, local feedback and cannot "declare done" on red. Rules stay honest because breaking them is visible. Cost: ~30–60 s per Stop for the gate; keep the suite fast.
