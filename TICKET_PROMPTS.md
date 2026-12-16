# Review Performance Metrics — ticket requests

Run one /ticket message at a time in Claude Code from the sensortower-task repository. Review the draft before approving creation. The skill creates a GitHub issue when gh resolves the repository and a local tickets/ file otherwise.

The numbered headings show the recommended implementation order. Use the actual issue numbers or local ticket IDs returned by the skill when recording dependencies. The numbers below are ordering labels.

Keep the exact messages you send and their results in ai.md. A proposed message in this file is not a record of a message sent. After all tickets are approved, use /feature with the returned reference, starting with the journal ticket.

## 1. Establish the AI and development journal

~~~text
/ticket "Read Draft 1 and the relevant reference contract in TICKET_PROMPTS.md. Establish the factual AI and development journal in ai.md and add a short instruction in CLAUDE.md for future sessions to append actual prompts, commands, full check outputs, failures, decisions and review results. Preserve earlier records, redact secrets, and reconcile only records available from the kickoff and ticketing sessions. Do not invent missing history or write the candidate's human reflection. Keep this documentation-only and leave protected hooks and settings unchanged."
~~~

## 2. Review storage and normalization

~~~text
/ticket "Read Draft 2 and the relevant reference contract in TICKET_PROMPTS.md. Add the review dataset and review schema, constraints, indexes and text normalization for the supplied JSON. Preserve original fields and identical source rows, support integer and string app IDs, and cover normalization and model behaviour in RSpec. Limit this ticket to storage and normalization. Include the actual work and checks in ai.md."
~~~

## 3. Import a review snapshot

~~~text
/ticket "Read Draft 3 and the relevant reference contract in TICKET_PROMPTS.md. Add the FILE=reviews.json Rails import task using the storage ticket. Validate before writing, preserve duplicate rows, make identical imports a no-op and require REPLACE=1 for a different snapshot. Make replacement atomic and handle concurrent imports safely on SQLite. Cover invalid input, rollback and reimport in RSpec. Record actual work and checks in ai.md."
~~~

## 4. Query keyword density

~~~text
/ticket "Read Draft 4 and the relevant reference contract in TICKET_PROMPTS.md. Add GET /api/v1/keyword-density using the imported reviews. Validate parameters and the term alias, use inclusive dates and literal normalized title or content matching, and return counts plus density_percent. Aggregate in SQLite with safe parameters. Cover invalid inputs, empty ranges, duplicates and query budget in RSpec. Leave the interval for the next ticket. Record actual work and checks in ai.md."
~~~

## 5. Add uncertainty estimates

~~~text
/ticket "Read Draft 5 and the relevant reference contract in TICKET_PROMPTS.md. Extend the keyword density response with the 95% Wilson interval, null for no reviews and four-decimal percentage bounds. Add calculation and request specs for zero, partial and full matches and the 5 out of 232 example. Use Ruby's standard library and explain the statistical limitations. Record actual work and checks in ai.md."
~~~

## 6. Verify the supplied examples independently

~~~text
/ticket "Read Draft 6 and the relevant reference contract in TICKET_PROMPTS.md. Add scripts/verify_examples.py using only Python's standard library. Compute the five examples directly from reviews.json, call the running API, compare counts and percentages, and exit nonzero on errors or mismatches. Default to localhost port 3000. Add small deterministic tests for the verifier where useful. Do not change the API. Record actual work and checks in ai.md."
~~~

## 7. Document and reconcile the submission

~~~text
/ticket "Read Draft 7 and the relevant reference contract in TICKET_PROMPTS.md. Write README.md with tested local setup, import, API, verification and bin/ci commands. Reconcile ai.md against the actual prompts, command outputs, failures, fixes and decisions available from every ticket. Add a factual Development log section explaining assumptions and how the design evolved. Ask me to supply missing records and my own human-written AI usage reflection before final submission. Do not invent history or claim checks passed without evidence."
~~~

# Draft ticket texts

These are proposed drafts for the /ticket skill to review and turn into issues or local ticket files. They are not created tickets. Adjust the wording and dependencies in the skill's preview before approving.

## Draft 1 — Establish the AI and development journal

### Problem

The evaluator needs to understand how the candidate directed and verified AI work. The project needs a reliable record of actual prompts, commands, outcomes and decisions from the start.

### Acceptance criteria

- Given the existing ai.md and available session records, when the journal is updated, then earlier records are preserved and actual user prompts and follow-ups are copied verbatim.
- Given a command or check is run, when its result is recorded, then ai.md includes the command, full relevant output, failures and fixes, with secrets and private review text removed.
- Given a new Claude Code session starts, when it reads CLAUDE.md, then it receives a short instruction to continue the journal and record actual ticket and review references.
- Given an earlier session or terminal output is unavailable, when the journal is reconciled, then the missing material is identified for the candidate to supply.

### Out of scope

No new hooks, telemetry services, automated personal reflection or changes to protected gate files.

### Technical notes

Update ai.md and CLAUDE.md only. Preserve the existing prompt history. Use collapsible Markdown for long output. No new gem or database migration is needed.

### Size

S

## Draft 2 — Store and normalize reviews

### Problem

An analyst needs consistent review data across numeric and string app IDs, while preserving individual source rows and their original text.

### Acceptance criteria

- Given numeric or string app IDs, when a review is stored, then its ID is represented as a string without altering case or leading zeros.
- Given review title or content containing HTML character references, Unicode or repeated whitespace, when normalized, then matching text is decoded once, NFKC-normalized, case-folded and whitespace-collapsed.
- Given two identical source rows, when stored in the same dataset, then both remain distinct by source position.
- Given invalid required fields or a rating outside 1 through 5, when validated, then the model and database constraints protect the stored data.

### Out of scope

No import task, API endpoint, confidence interval or authentication.

### Technical notes

Add review dataset and review migrations, model validations and a focused normalizer with RSpec coverage. Index dataset, app ID and review date, and make source position unique within a dataset. Store the source digest in dataset metadata. Use the generated SQLite database and Ruby's built-in facilities. Update ai.md with the actual work and checks.

### Size

M

## Draft 3 — Import a review snapshot safely

### Problem

The analyst needs a repeatable way to load the supplied JSON without duplicating reviews or losing the previous dataset on a failed import.

### Acceptance criteria

- Given a valid file, when FILE=reviews.json bin/rails reviews:import runs, then all source rows are stored and the digest, row count and outcome are reported.
- Given the same file bytes are imported again, when the task runs, then it makes no change.
- Given different bytes and an active dataset, when the task runs without REPLACE=1, then it fails without changing the data.
- Given an explicit replacement, when validation succeeds, then the dataset changes atomically. Invalid input, a database failure or a competing import leaves a complete valid dataset.
- Given malformed JSON or invalid rows, when import fails, then the task exits unsuccessfully and reports positions and reasons without printing review bodies.

### Out of scope

No HTTP import endpoint or background processing.

### Technical notes

Build on the storage ticket. Validate before writing, insert in batches and use SQLite-safe transaction and concurrency handling. Test rollback and idempotency with small fixtures. No new gem is needed. Update ai.md with actual work and checks.

### Size

M

## Draft 4 — Query keyword density

### Problem

An app analyst needs to compare the share of reviews mentioning a term for a specific app and inclusive date range.

### Acceptance criteria

- Given valid app_id, start_date, end_date and keyword_term, when GET /api/v1/keyword-density is called, then the JSON includes the request fields, total_reviews, matching_reviews and density_percent.
- Given the alias term, when it is the only term parameter, then it behaves like keyword_term. Given both names, missing or blank values, invalid dates, reversed dates or oversized values, then the response is HTTP 400 with field errors.
- Given a term occurring repeatedly or in both title and content, when counted, then the review contributes one match. Matching is literal and uses the same normalization as import, with no match across field boundaries.
- Given a valid range with no reviews, when queried, then the response is HTTP 200 with zero counts and null density. A nonempty range with no matches returns 0.0 percent.
- Given the supplied Roblox example, when queried for fun game from 2025-01-01 through 2025-03-31, then 5 of 232 reviews match and density_percent is 2.1552.

### Out of scope

No confidence interval yet, frontend, authentication or search service.

### Technical notes

Build on the import ticket. Aggregate in SQLite with parameterized literal substring matching. Treat percent signs, underscores and SQL syntax as text. Avoid loading review bodies into Ruby. Test request contracts, boundaries and query count. Update ai.md with actual work and checks.

### Size

M

## Draft 5 — Add a Wilson confidence interval

### Problem

An analyst comparing percentages needs to see how uncertain a result may be when the sample is small.

### Acceptance criteria

- Given a nonempty result, when the endpoint responds, then confidence_interval includes method wilson, level 0.95 and lower_percent and upper_percent rounded to four decimal places.
- Given no reviews, when the endpoint responds, then confidence_interval is null.
- Given 5 matches among 232 reviews, when the interval is calculated, then its percentage bounds are 0.924 and 4.945.
- Given zero matches, all matches or a small sample, when calculated, then bounds remain within 0 to 100 and calculation specs pass.

### Out of scope

No trend analysis, forecasting or additional API endpoints.

### Technical notes

Build on the API ticket. Use z = 1.959963984540054 and Ruby's standard library. Explain the binomial assumption and selection bias limitations in the documentation. Update ai.md with actual work and checks.

### Size

S

## Draft 6 — Verify the examples independently

### Problem

An evaluator needs a way to check the API against the original data without relying on the same Rails query logic.

### Acceptance criteria

- Given reviews.json and a running server, when python3 scripts/verify_examples.py runs, then it independently calculates the five reference examples and compares counts and percentages with the API.
- Given a mismatch, invalid file or unavailable server, when the verifier runs, then it reports the failure and exits nonzero.
- Given the supplied dataset and correct API, when the verifier runs, then all five examples pass.

### Out of scope

No changes to the API contract or Python package dependencies.

### Technical notes

Build on the interval ticket. Use Python's standard library and default to localhost port 3000. Use the Verified examples section as a review aid and calculate from raw JSON. Add small deterministic tests where useful. Update ai.md with actual work and checks.

### Size

S

## Draft 7 — Document and reconcile the submission

### Problem

The evaluator needs reproducible local instructions and a clear account of assumptions, development decisions and AI use.

### Acceptance criteria

- Given a fresh checkout with the supplied data, when the README instructions are followed, then the app can be prepared, imported, started and queried locally.
- Given the running app, when the documented verifier and bin/ci run, then the README explains the commands and any observed limitations.
- Given completed tickets and available records, when ai.md is reviewed, then it contains the actual prompts, relevant full command and check outputs, failures, decisions and review references.
- Given the development work, when the Development log is read, then it explains open questions, assumptions, alternatives, duplicate handling and how decisions evolved.
- Given missing records or the candidate's unwritten reflection, when the submission is reviewed, then the remaining human work is identified honestly.

### Out of scope

No invented test results or AI-written prose presented as the candidate's personal account.

### Technical notes

Build on the storage, import, API, interval and verifier tickets. Update README.md and ai.md. The candidate supplies the human-written explanation of strategic AI use. No new dependencies or migrations.

### Size

S


# Reference contracts

Use these details when reviewing each /ticket draft. If a draft is too large, let /ticket propose smaller tickets and review their dependencies before approving.

## Journal contract

Keep ai.md as the canonical journal. Preserve earlier records and append the exact user prompts and follow-up messages actually sent, commands and complete check outputs, failures and fixes, decisions, review findings and ticket references. Use collapsible Markdown for long output. Include setup and import outputs as well as test and CI results. Copy the repository skill instructions and applicable project rules used in the work into a collapsed appendix once per version. Remove credentials and private review text. State when a source is unavailable or redacted.

Add a short instruction to CLAUDE.md so later sessions continue the journal. Reconcile earlier visible records with the candidate's help. Claude cannot recover unseen sessions or terminal output. Do not introduce hooks, change protected files or invent actions.

The candidate personally writes the final explanation of strategic AI use in ai.md. It should explain the division of work, checks personally performed, decisions and changes, and what the candidate would do differently. AI may organise factual evidence and review the candidate's text if asked. It must not present generated prose as human-written.

## Product contract

The product helps an app analyst measure the percentage of reviews mentioning a keyword during an inclusive date range. Deliver a command-line import, a read-only JSON endpoint and a Wilson confidence interval. Include independent verification and a README.

Use the Rails and Ruby versions generated by the kit, RSpec and the generated SQLite database. Pin actual versions. Keep controllers thin, queries in model scopes or a focused query object when warranted, and multi-model import logic in a focused importer. Follow the kit's conventions and gates. Avoid additional gems unless a ticket names the gem, explains the need and considers the built-in alternative.

Do not add a frontend, authentication, background jobs, a full-text search platform or external services to the application. Preserve the source files. Run tests first and add behaviour-focused specs for each acceptance criterion. Never weaken tests or change protected gate files to make a check pass.

### Source data and decisions

The supplied JSON has a reviews array containing 10,000 rows and 88 distinct app IDs. Dates run from 2025-01-01 through 2025-11-17. There are 5,000 string IDs and 5,000 integer IDs. Titles are empty in 5,000 rows. Some text contains HTML character references. There are eight extra exact duplicate rows. No stable review ID is provided.

Preserve identical rows because different reviewers may have submitted identical text. Store the original fields and normalized text. Trim string IDs without changing case or leading zeros. Convert positive integer IDs to decimal strings. Treat missing or null title and content as empty strings. Normalize text by decoding HTML character references once, applying Unicode NFKC and case folding, then collapsing whitespace and trimming. Support the character references found in the source.

### Import contract

Store one active dataset with the SHA-256 digest of the original file bytes. Each review retains its source row position. Validate the complete JSON before changing stored data. Require a reviews array, valid app IDs, real ISO calendar dates, two-letter country codes and integer ratings from 1 through 5. Uppercase country codes. Reject non-string, non-null text values. Report invalid rows by position and reason without printing their contents.

Use a Rails task invoked as follows

~~~sh
FILE=reviews.json bin/rails reviews:import
~~~

Reimporting identical bytes is a no-op. Reject a different file when an active dataset exists unless replacement is explicitly requested.

~~~sh
REPLACE=1 FILE=reviews.json bin/rails reviews:import
~~~

Insert in batches and replace the dataset and its rows in one transaction. Use a SQLite-safe approach to serialize concurrent imports or reject a competing import cleanly. Readers must see a complete old or new dataset. On failure leave the previous dataset intact and exit unsuccessfully. Print the digest, row count and whether the dataset changed. Changing file whitespace changes the digest.

### API contract

Implement GET /api/v1/keyword-density with app_id, start_date, end_date and keyword_term. Accept term as an alias because the brief's example uses it. Reject requests that contain both names. Echo the trimmed, case-preserved term.

Require a nonblank app ID and term. Limit IDs to 255 characters and terms to 200 characters. Reject array and object values. Require real YYYY-MM-DD dates with start_date on or before end_date. Both dates are inclusive. Return HTTP 400 with structured field errors for invalid input. Return HTTP 200 with zero total and null density when no reviews match the app and date range.

A review matches if the normalized term is a literal substring of its title or content. Count each review once even if both fields match or the term appears repeatedly. Do not match across the title and content boundary. Do not stem words or impose word boundaries. Treat percent signs, underscores and SQL metacharacters literally.

Density is matching_reviews divided by total_reviews, multiplied by 100 and rounded to four decimal places. Return 0.0 for a nonempty sample with no matches. Query the filtered rows in the database and compute counts with one aggregate query where practical. Use safely parameterized values and an index on dataset, app ID and review date. SQLite's literal substring functions can be used with normalized text. Do not load review bodies into Ruby for a request.

The first API ticket returns app_id, start_date, end_date, keyword_term, total_reviews, matching_reviews and density_percent. The next ticket adds confidence_interval.

### Product extension

Add a 95% Wilson score interval for the matching proportion. Return method wilson, level 0.95, lower_percent and upper_percent, with bounds rounded to four decimal places. Use z = 1.959963984540054. Return a null interval when there are no reviews. Clamp bounds to the range 0 to 100 where needed for floating point precision.

The interval helps analysts interpret small samples. Explain in the README that it assumes a binomial model and that selection bias, correlated reviews and duplicates can limit its interpretation. It does not establish that the dataset represents all app users.

### Verified examples

These counts were independently calculated from the supplied JSON using the matching rules above.

| App ID | Inclusive dates | Term | Total | Matching | Density |
| --- | --- | --- | ---: | ---: | ---: |
| com.roblox.client | 2025-01-01 to 2025-03-31 | fun game | 232 | 5 | 2.1552% |
| com.roblox.client | 2025-01-01 to 2025-03-31 | bug | 232 | 18 | 7.7586% |
| com.duolingo | 2025-01-01 to 2025-03-31 | ads | 126 | 17 | 13.4921% |
| 431946152 | 2025-01-01 to 2025-03-31 | bug | 251 | 11 | 4.3825% |
| com.snapchat.android | 2025-01-01 to 2025-03-31 | update | 21 | 3 | 14.2857% |

For 5 matches out of 232, the Wilson interval is 0.924% to 4.945% after rounding.

~~~sh
curl --get http://localhost:3000/api/v1/keyword-density --data-urlencode 'app_id=com.roblox.client' --data-urlencode 'start_date=2025-01-01' --data-urlencode 'end_date=2025-03-31' --data-urlencode 'keyword_term=fun game'
~~~

## Documentation contract

README.md should list tested Ruby, Rails, SQLite and Bundler versions, prerequisites, database preparation, import, server startup, curl, independent verification and bin/ci commands. Explain invalid responses, reimport, explicit replacement, matching, normalization and confidence interval limitations. Report commands actually run and any unverified checks.

Use ai.md for the development log as well as the AI usage journal. Record open questions, assumptions, data observations, alternatives, decisions that changed and real verification results as work proceeds. Explain why reviews are counted instead of occurrences and why duplicate source rows are preserved. The candidate supplies the personally written AI usage explanation before submission.

## Implementation order

After the journal ticket is implemented, use /feature with the actual reference for each approved ticket in dependency order. For a local file named 0001, use /feature 0001. For a GitHub issue, use its actual issue number. Review each diff and quality gate before merging, then sync main before the next ticket. Use the kit's review and delivery workflow. Record the resulting references in ai.md.
