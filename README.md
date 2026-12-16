# Review Performance Metrics

An app analyst picks an app, an inclusive date range and a keyword. This Rails app answers what share of that app's reviews in the range mention the keyword, and how uncertain that share is (a 95% Wilson interval). Reviews come from a supplied JSON snapshot that a command-line task imports. A read-only JSON endpoint serves the numbers, and a separate Python script checks the endpoint against the raw file.

The development log and the AI usage journal are in [ai.md](ai.md).

## Tested with

The commands below were run on a fresh `git clone` of `main` at `398a8ce` on 2026-12-16, and the outputs shown are from that run. The full transcript is in [ai.md](ai.md), under "Fresh-checkout run". The server was started as `bin/rails server -P <pid file>` so it could be stopped afterwards; the `-P` flag only adds the pid file.

| Tool | Version |
|---|---|
| macOS (Apple Silicon) | 14.6, arm64 |
| Ruby | 3.4.13 (`.ruby-version`) |
| Rails | 8.1.4.1 |
| Bundler | 2.7.1 |
| SQLite | library 3.54.1, `sqlite3` gem 2.10.2 |
| Python (verifier only) | 3.14.7, standard library only |

Not tested: Linux, Windows, other Ruby versions.

## Prerequisites

- Ruby 3.4.13 (for example with rbenv or mise) and Bundler.
- SQLite 3. The `sqlite3` gem bundles its own library; no server is needed.
- Python 3 for the verifier, and `jq` for `bin/ci`'s hook self-test.
- Access to this repository, which is private.
- The supplied `reviews.json`. It is **not in this repository**. Put a copy in the project root and do not commit it (see Known limitations).

## Set up

```sh
git clone https://github.com/fokcep/sensortower-task.git
cd sensortower-task
bin/setup --skip-server   # installs gems, prepares storage/development.sqlite3
cp /path/to/reviews.json reviews.json
```

## Import the reviews

```sh
FILE=reviews.json bin/rails reviews:import
```

```text
outcome: imported
digest: ef3aa793fd8bd02321360be1d2e9b40594546954a5838175a8810ebdc0a5425f
rows: 10000
changed: yes
```

- **Reimporting the same file** changes nothing (`outcome: unchanged`, `changed: no`, exit 0). A snapshot is identified by the SHA-256 of its raw bytes, so even a whitespace change makes a different snapshot.
- **A different file** is refused while a dataset is active (exit 1, nothing changed):

  ```text
  Import failed: a different snapshot is already active (digest ef3aa793fd8bd02321360be1d2e9b40594546954a5838175a8810ebdc0a5425f); rerun with REPLACE=1 to replace it. Nothing was changed
  ```

  To replace the data, pass `REPLACE=1`:

  ```sh
  REPLACE=1 FILE=other.json bin/rails reviews:import
  ```

  ```text
  outcome: replaced
  digest: 4f698b4fcd516b4646e8a73008d2c38e82a3bae3ccc6b74d6233852ea7315f63
  rows: 2
  changed: yes
  ```

  (`other.json` here was a copy of `spec/fixtures/files/reviews/valid_other.json`. The supplied file was imported again afterwards with `REPLACE=1`.)
- **Validation before anything is written.** The whole file is checked first: a non-empty `reviews` array; app IDs that are positive integers or non-blank strings of at most 255 characters; real `YYYY-MM-DD` dates; two-letter country codes; integer ratings from 1 to 5; and a title and content that are strings or null. On failure the task prints `Import failed: <reason>` to stderr, then up to 20 problems, then `... and N more` if there are more, and exits 1. Problems name the file (e.g. `file is not valid JSON`, `reviews array must contain at least one review`) or a row: `reviews[i].field: reason` and `reviews[i]: must be an object`, with 0-based positions. Review text is never printed.
- **Atomic replacement.** The new dataset replaces the old one in a single SQLite transaction, which takes the write lock at its start. It is designed so that a failed or concurrent import leaves the previous data complete. Rollback on failure and rejection of a competing import are tested; readers never seeing a partial dataset follows from that design but has no test of its own.

## Run the server and query

```sh
bin/rails server            # http://localhost:3000 (bin/dev does the same)
```

```sh
curl --get http://localhost:3000/api/v1/keyword-density \
  --data-urlencode 'app_id=com.roblox.client' \
  --data-urlencode 'start_date=2025-01-01' \
  --data-urlencode 'end_date=2025-03-31' \
  --data-urlencode 'keyword_term=fun game'
```

```json
{"app_id":"com.roblox.client","start_date":"2025-01-01","end_date":"2025-03-31","keyword_term":"fun game","total_reviews":232,"matching_reviews":5,"density_percent":2.1552,"confidence_interval":{"method":"wilson","level":0.95,"lower_percent":0.924,"upper_percent":4.945}}
```

### Parameters and errors

| Parameter | Rule |
|---|---|
| `app_id` | Required. Trimmed; at most 255 characters. Integer IDs from the file are stored as decimal strings, so query `431946152`. |
| `start_date`, `end_date` | Required. Real `YYYY-MM-DD` dates, start on or before end. **Both dates are included.** |
| `keyword_term` (alias `term`) | Required, exactly one of the two names. Trimmed, case kept in the response, at most 200 characters. |

Any violation returns **HTTP 400** with one entry per field, keyed by the parameter name you sent:

```json
{"errors":{"start_date":["must be a real date in YYYY-MM-DD format"]}}
```

Arrays or objects (`app_id[]=…`) give "must be a single value". Sending both `keyword_term` and `term` gives "cannot be combined with keyword_term". When no reviews match the app and range, including before any import, the response is HTTP 200 with `total_reviews: 0`, `density_percent: null` and `confidence_interval: null`. A non-empty range with no match gives `density_percent: 0.0`.

### What counts as a match

- **Reviews, not occurrences.** `matching_reviews` counts reviews whose **title or content** contains the term. A review counts once, however often the term appears, and also when it appears in both fields. The density is a share of reviews (matching ÷ total × 100, rounded to four decimals), which is what "how many reviews mention X" asks. Counting occurrences would let one long review dominate.
- **Literal substring.** No stemming, no word boundaries (`fun` matches `funny`), and no match across the title/content boundary. `%`, `_` and quotes are plain text.
- **Normalization, the same for stored text and the term:**
  - HTML character references are decoded once (`&#39;` becomes `'`, `&amp;lt;` becomes `&lt;`);
  - Unicode NFKC is applied, so full-width `ＦＵＮ` becomes `FUN`;
  - text is case-folded, so `Straße` matches `strasse`;
  - whitespace runs collapse to one space and the ends are trimmed.

  The original text is stored unchanged next to the normalized form.
- **Duplicate rows are kept.** The file has no review ID, and 8 rows are exact copies of others. Different people can write identical short reviews, so every source row is stored and counted, distinguished by its position in the file. See the interval caveats below.

### Confidence interval

`GET /api/v1/keyword-density` reports, next to `density_percent`, a 95% Wilson score interval for the share of reviews that mention the term:

```json
"confidence_interval": { "method": "wilson", "level": 0.95, "lower_percent": 0.924, "upper_percent": 4.945 }
```

That example is 5 matching reviews out of 232: an observed 2.1552%, with an interval of 0.924% to 4.945%. The bounds are percentages rounded to four decimals and kept within 0 to 100. The interval is `null` when the app and date range have no reviews. The Wilson interval is used instead of the simple normal approximation because it stays inside 0–100% and behaves sensibly for small samples and for 0 or all matches.

What the interval does and does not say:

- **It assumes a binomial model.** Each review is treated as an independent draw with the same probability of mentioning the term. The interval only describes random sampling variability under that model. It narrows as the number of reviews grows, and it covers no other source of error.
- **Selection bias.** Reviews come from users who chose to write one, in the stores and countries covered by the file. The interval says nothing about how far that group differs from all users of the app. It does not establish that the dataset represents all users.
- **Correlated reviews.** Bursts after an update, review campaigns, or several reviews by the same person are not independent. The real uncertainty is then larger than the interval suggests.
- **Duplicates.** Identical source rows are kept and counted separately, because different people may have written the same text. If some are true duplicates, they count as extra independent evidence and make the interval too narrow.
- **Matching rules.** The interval is about the share of reviews matching the term as defined (normalized, literal substring). It does not capture synonyms, misspellings or other languages.

## Verify independently

`scripts/verify_examples.py` recomputes the five reference examples directly from `reviews.json` (Python standard library, no Rails code) and compares counts, density and interval with the running API:

```sh
python3 scripts/verify_examples.py --file reviews.json   # --base-url defaults to http://localhost:3000
```

```text
PASS com.roblox.client 2025-01-01..2025-03-31 'fun game': expected 5/232 = 2.1552%, API 5/232 = 2.1552%
PASS com.roblox.client 2025-01-01..2025-03-31 'bug': expected 18/232 = 7.7586%, API 18/232 = 7.7586%
PASS com.duolingo 2025-01-01..2025-03-31 'ads': expected 17/126 = 13.4921%, API 17/126 = 13.4921%
PASS 431946152 2025-01-01..2025-03-31 'bug': expected 11/251 = 4.3825%, API 11/251 = 4.3825%
PASS com.snapchat.android 2025-01-01..2025-03-31 'update': expected 3/21 = 14.2857%, API 3/21 = 14.2857%
5 of 5 examples match
```

Exit status: 0 when all examples match, 1 on a mismatch, 2 for an invalid file or an unreachable or failing API. Its own tests: `python3 -m unittest discover -s scripts` (20 tests, OK).

## Quality gate

```sh
bin/ci
```

This runs, in order: setup, RuboCop, the guardrail hook self-test (41 checks), bundler-audit, the importmap audit, Brakeman, RSpec with the coverage gate, and the seeds. On the fresh clone: `✅ Continuous Integration passed`, 144 examples, 0 failures, line coverage 253/253 (100%), branch coverage 88/90 (97.77%), Brakeman "No warnings found".

The end-to-end checks against the real data are not part of `bin/ci`, because `reviews.json` is not in the repository. Run them with:

```sh
REVIEWS_JSON=reviews.json COVERAGE=false bin/rspec spec/requests/keyword_densities_verified_examples_spec.rb   # 6 examples, 0 failures
```

## Known limitations (observed)

- **The verifier's Python tests are not run by `bin/ci`.** The step belongs in `config/ci.rb`, a human-owned file; the proposed line is in PR #13.
- **Compiled Python files are committed.** `scripts/__pycache__/*.pyc` came in with PR #13, and running the verifier or its tests modifies them, so `git status` shows changes afterwards. They should be removed and `__pycache__/` ignored, in a follow-up.
- **`reviews.json` is not git-ignored.** A copy in the project root shows as untracked, so take care not to commit it.
- **Invalid UTF-8 in the query string** (e.g. `keyword_term=%FF`) gets Rails' HTML 400 page, not the JSON error shape. Rails raises it before the controller's handlers run.
- **Malformed JSON on import** is reported as "file is not valid JSON" without a line or column.
- **Parameter trimming is ASCII-only.** `app_id` and the term are trimmed with Ruby `String#strip`. Observed with `KeywordDensityParams`: an `app_id` with a leading U+3000 ideographic space is kept as is, so it would not match the stored ID. A term surrounded by U+3000 is echoed with them, and they count towards the 200-character limit. Matching itself is unaffected, because the normalized term collapses and trims all Unicode whitespace (`normalized_term: "fun"`).
- **Verifier inputs.** A malformed `--base-url`, or an API that returns a non-numeric percentage, makes the verifier stop with a traceback and exit 1 instead of a clean exit 2 (review of PR #13, SHOULD 2).
- **Character references beyond those in the supplied file.** The app decodes with Ruby's `CGI.unescapeHTML`: numeric references plus `&amp; &lt; &gt; &quot; &apos;`. The Python verifier decodes any semicolon-terminated reference, including all HTML5 named ones such as `&eacute;`, and some legacy names at the start of a token, such as `&notit;` becoming `¬it;`. The supplied file uses only `&#34; &#39; &amp; &gt; &lt;`, and both agree on all 10,000 rows.
