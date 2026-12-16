#!/usr/bin/env python3
"""Verify the keyword-density API against the raw reviews.json, independently of Rails.

For each reference query it computes, directly from the source JSON and the
rules in TICKET_PROMPTS.md (not the Rails code), the total and matching review
counts, the density and the 95% Wilson interval. It then calls the running
API and compares them. Only the queries are built in; the expected numbers are
always computed from the data. Standard library only; review text is never
printed.

Usage:
    python3 scripts/verify_examples.py [--file reviews.json] [--base-url http://localhost:3000]

Exit status: 0 every example matches, 1 at least one mismatch,
2 invalid input file or the API is unreachable or answers with an error.
"""

import argparse
import html
import json
import math
import re
import sys
import unicodedata
import urllib.error
import urllib.parse
import urllib.request

EXAMPLES = (  # app_id, start_date, end_date (inclusive), term
    ("com.roblox.client", "2025-01-01", "2025-03-31", "fun game"),
    ("com.roblox.client", "2025-01-01", "2025-03-31", "bug"),
    ("com.duolingo", "2025-01-01", "2025-03-31", "ads"),
    ("431946152", "2025-01-01", "2025-03-31", "bug"),
    ("com.snapchat.android", "2025-01-01", "2025-03-31", "update"),
)
Z = 1.959963984540054
# The API rounds percentages to four decimals; the verifier compares its
# unrounded values within one unit of the fourth decimal.
TOLERANCE = 1e-4
TIMEOUT_SECONDS = 10
# A character reference is "&name;", "&#123;" or "&#x7B;" with its semicolon.
# html.unescape on the whole text would also apply the HTML5 browser rule that
# decodes some names without one ("&not good" -> "¬ good"), which is error
# recovery for HTML, not a reference in review text.
CHARACTER_REFERENCE = re.compile(r"&(?:#[0-9]+|#[xX][0-9a-fA-F]+|[A-Za-z][A-Za-z0-9]*);")


class VerificationError(Exception):
    """Invalid input file or an API that cannot be queried (exit status 2)."""


def normalize(text):
    """Decode HTML character references once, NFKC, case-fold, collapse whitespace."""
    if text is None:
        return ""
    decoded = CHARACTER_REFERENCE.sub(lambda match: html.unescape(match.group(0)), text)
    return " ".join(unicodedata.normalize("NFKC", decoded).casefold().split())


def normalize_app_id(value):
    if isinstance(value, int) and not isinstance(value, bool) and value > 0:
        return str(value)
    if isinstance(value, str) and value.strip():
        return value.strip()
    return None


def load_reviews(path):
    """Return [(app_id, date, normalized title, normalized content)] or raise VerificationError."""
    try:
        with open(path, "rb") as handle:
            document = json.loads(handle.read().decode("utf-8"))
    except OSError as error:
        raise VerificationError(f"cannot read {path}: {error.strerror or error}") from None
    except (UnicodeDecodeError, json.JSONDecodeError):
        raise VerificationError(f"{path} is not valid JSON") from None
    rows = document.get("reviews") if isinstance(document, dict) else None
    if not isinstance(rows, list):
        raise VerificationError(f"{path} has no top-level reviews array")
    return [_review(row, position) for position, row in enumerate(rows)]


def _review(row, position):
    app_id = normalize_app_id(row.get("app_id")) if isinstance(row, dict) else None
    date = row.get("date") if isinstance(row, dict) else None
    texts = [row.get(field) for field in ("title", "content")] if isinstance(row, dict) else [0]
    if app_id is None or not isinstance(date, str) or not all(t is None or isinstance(t, str) for t in texts):
        raise VerificationError(f"reviews[{position}] lacks a valid app_id, date, title or content")
    return app_id, date, normalize(texts[0]), normalize(texts[1])


def wilson(matching, total):
    """95% Wilson score interval as unrounded percentages, clamped to 0..100."""
    share = matching / total
    z2n = Z * Z / total
    center = (share + z2n / 2) / (1 + z2n)
    half = Z * math.sqrt(share * (1 - share) / total + z2n / (4 * total)) / (1 + z2n)
    return min(max(center - half, 0.0), 1.0) * 100, min(max(center + half, 0.0), 1.0) * 100


def expected(reviews, app_id, start_date, end_date, term):
    """Counts, density and interval computed from the source rows."""
    needle = normalize(term.strip())
    in_range = [r for r in reviews if r[0] == app_id.strip() and start_date <= r[1] <= end_date]
    matching = sum(1 for r in in_range if needle in r[2] or needle in r[3])
    total = len(in_range)
    if total == 0:
        return {"total_reviews": 0, "matching_reviews": 0, "density_percent": None, "confidence_interval": None}
    lower, upper = wilson(matching, total)
    return {"total_reviews": total, "matching_reviews": matching, "density_percent": matching * 100 / total,
            "confidence_interval": {"lower_percent": lower, "upper_percent": upper}}


def fetch(base_url, app_id, start_date, end_date, term):
    query = urllib.parse.urlencode({"app_id": app_id, "start_date": start_date, "end_date": end_date, "keyword_term": term})
    url = f"{base_url.rstrip('/')}/api/v1/keyword-density?{query}"
    try:
        with urllib.request.urlopen(url, timeout=TIMEOUT_SECONDS) as response:
            answer = json.loads(response.read().decode("utf-8"))
    except urllib.error.HTTPError as error:
        raise VerificationError(f"{url} answered HTTP {error.code}") from None
    except (urllib.error.URLError, OSError) as error:
        raise VerificationError(f"cannot reach {base_url}: {getattr(error, 'reason', error)}") from None
    except (UnicodeDecodeError, json.JSONDecodeError):
        raise VerificationError(f"{url} did not answer with JSON") from None
    if not isinstance(answer, dict):
        raise VerificationError(f"{url} did not answer with a JSON object")
    return answer


def compare(want, got):
    """Names of the fields where the API differs from the independent calculation."""
    differences = [k for k in ("total_reviews", "matching_reviews") if got.get(k) != want[k]]
    differences += _percent_differences("density_percent", want["density_percent"], got.get("density_percent"))
    want_ci, got_ci = want["confidence_interval"], got.get("confidence_interval")
    if want_ci is None or not isinstance(got_ci, dict):
        differences += [] if want_ci is None and got_ci is None else ["confidence_interval"]
    else:
        for key in ("lower_percent", "upper_percent"):
            differences += _percent_differences(f"confidence_interval.{key}", want_ci[key], got_ci.get(key))
    return differences


def _percent_differences(name, want, got):
    if want is None or got is None:
        return [] if want is got else [name]
    if isinstance(got, bool) or not isinstance(got, (int, float)):
        return [name]
    return [] if abs(got - want) <= TOLERANCE else [name]


def _describe(result):
    density = result.get("density_percent")
    return f"{result.get('matching_reviews')}/{result.get('total_reviews')} = " + ("null" if density is None else f"{density:.4f}%")


def main(argv=None, examples=EXAMPLES):
    parser = argparse.ArgumentParser(description="Verify the keyword-density API against the raw reviews.json.")
    parser.add_argument("--file", default="reviews.json", help="path to the supplied reviews.json (default: reviews.json)")
    parser.add_argument("--base-url", default="http://localhost:3000", help="API base URL (default: http://localhost:3000)")
    args = parser.parse_args(argv)
    try:
        reviews = load_reviews(args.file)
        failures = 0
        for app_id, start_date, end_date, term in examples:
            want = expected(reviews, app_id, start_date, end_date, term)
            got = fetch(args.base_url, app_id, start_date, end_date, term)
            differences = compare(want, got)
            failures += bool(differences)
            label = f"{app_id} {start_date}..{end_date} {term!r}"
            print(f"{'FAIL' if differences else 'PASS'} {label}: expected {_describe(want)}, API {_describe(got)}"
                  + (f" (differs in {', '.join(differences)})" if differences else ""))
    except VerificationError as error:
        print(f"ERROR: {error}", file=sys.stderr)
        return 2
    print(f"{len(examples) - failures} of {len(examples)} examples match")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
