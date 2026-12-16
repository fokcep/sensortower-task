# Sensor Tower take-home — Review Performance Metrics backlog

Context for every ticket: [TICKET_PROMPTS.md](TICKET_PROMPTS.md). Take acceptance criteria, out-of-scope items,
technical notes and size from the matching "Draft N" section, and apply the "Reference contracts" section
(journal, product, source data, import, API, product extension, verified examples, documentation).
One bullet per draft, in draft order; the order is the implementation order.

- Establish the factual AI and development journal in ai.md and a CLAUDE.md instruction for future sessions to keep it (Draft 1) #1
- Store and normalize reviews: review dataset and review tables, constraints, indexes and text normalization for the supplied JSON (Draft 2) (depends: previous) #2
- Import a review snapshot safely with FILE=reviews.json bin/rails reviews:import, idempotent reimport and explicit REPLACE=1 (Draft 3) (depends: previous) #3
- Query keyword density with GET /api/v1/keyword-density for an app, inclusive date range and literal term (Draft 4) (depends: previous) #4
- Add a 95% Wilson confidence interval to the keyword density response (Draft 5) (depends: previous) #5
- Verify the supplied examples independently with scripts/verify_examples.py against reviews.json and the running API (Draft 6) (depends: previous) #6
- Document and reconcile the submission: README.md setup/import/API/verification and a reconciled ai.md development log (Draft 7) (depends: previous) #7
