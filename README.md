# Review Performance Metrics

## Confidence interval for keyword density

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

---

# README

This README would normally document whatever steps are necessary to get the
application up and running.

Things you may want to cover:

* Ruby version

* System dependencies

* Configuration

* Database creation

* Database initialization

* How to run the test suite

* Services (job queues, cache servers, search engines, etc.)

* Deployment instructions

* ...
