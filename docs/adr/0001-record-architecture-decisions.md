# 1. Record architecture decisions
Date: 2026-10-14 · Status: Accepted

## Context
A small team using AI agents needs decisions to be discoverable by both humans and agents. Chat history and Slack are not.

## Decision
We record every non-obvious decision as a short ADR in `docs/adr/NNNN-title.md` (Context / Decision / Consequences). CLAUDE.md links here so agents read them.

## Consequences
Decisions become reviewable in PRs. Agents stop re-proposing rejected ideas. Slight writing overhead per decision.
