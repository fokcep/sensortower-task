"""Deterministic tests for scripts/verify_examples.py (standard library only).

Run: python3 -m unittest discover -s scripts -v
"""

import contextlib
import http.server
import io
import json
import os
import socket
import sys
import tempfile
import threading
import unittest
import urllib.parse

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import verify_examples as verifier  # noqa: E402

ROWS = [
    {"app_id": "com.example.app", "date": "2025-01-01", "country": "US", "rating": 5, "title": "Fun &amp; Game", "content": "x"},
    {"app_id": "com.example.app", "date": "2025-01-31", "country": "US", "rating": 1, "title": "", "content": "a FUN  GAME, fun game"},
    {"app_id": "com.example.app", "date": "2025-01-31", "country": "US", "rating": 1, "title": "", "content": "a FUN  GAME, fun game"},
    {"app_id": "com.example.app", "date": "2025-02-01", "country": "US", "rating": 3, "title": "fun", "content": "game"},
    {"app_id": "com.example.app", "date": "2024-12-31", "country": "US", "rating": 3, "content": "fun game"},
    {"app_id": 431946152, "date": "2025-01-15", "country": "GB", "rating": 2, "title": None, "content": "ｆｕｎ ｇａｍｅ"},
]
EXAMPLE = ("com.example.app", "2025-01-01", "2025-02-28", "fun game")


def write_json(document):
    handle = tempfile.NamedTemporaryFile("w", suffix=".json", delete=False, encoding="utf-8")
    with handle:
        json.dump(document, handle)
    return handle.name


class FakeApi:
    """A local HTTP server answering /api/v1/keyword-density with a canned body."""

    def __init__(self, status=200, body=None):
        api = self
        self.status = status
        self.body = body or {}
        self.requests = []

        class Handler(http.server.BaseHTTPRequestHandler):
            def do_GET(self):  # noqa: N802 (http.server API)
                api.requests.append(urllib.parse.parse_qs(urllib.parse.urlparse(self.path).query))
                payload = json.dumps(api.body).encode()
                self.send_response(api.status)
                self.send_header("Content-Type", "application/json")
                self.send_header("Content-Length", str(len(payload)))
                self.end_headers()
                self.wfile.write(payload)

            def log_message(self, format, *args):  # noqa: A002 (http.server API)
                pass

        self.server = http.server.HTTPServer(("127.0.0.1", 0), Handler)
        self.url = f"http://127.0.0.1:{self.server.server_address[1]}"
        threading.Thread(target=self.server.serve_forever, daemon=True).start()

    def close(self):
        self.server.shutdown()
        self.server.server_close()


def correct_body():
    # 4 reviews of com.example.app in range; 2 match (the duplicate pair). 2 of 4 = 50%.
    return {"total_reviews": 4, "matching_reviews": 2, "density_percent": 50.0,
            "confidence_interval": {"method": "wilson", "level": 0.95, "lower_percent": 15.0039, "upper_percent": 84.9961}}


def run_main(args, examples=(EXAMPLE,)):
    out, err = io.StringIO(), io.StringIO()
    with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
        status = verifier.main(args, examples=examples)
    return status, out.getvalue(), err.getvalue()


class NormalizeTest(unittest.TestCase):
    def test_decodes_character_references_once(self):
        self.assertEqual(verifier.normalize("it&#39;s &amp;lt; &#34;ok&#34;"), 'it\'s &lt; "ok"')

    def test_decodes_only_references_terminated_by_a_semicolon(self):
        # html.unescape alone would turn the bare "&not" into "¬" (HTML5 legacy rule);
        # an ampersand before a word in review text is not a character reference.
        self.assertEqual(verifier.normalize("Q&A &not good &not; &amp"), "q&a &not good ¬ &amp")

    def test_applies_nfkc_casefold_and_collapses_whitespace(self):
        self.assertEqual(verifier.normalize("  ＦＵＮ\n\t Straße  "), "fun strasse")

    def test_treats_null_as_empty(self):
        self.assertEqual(verifier.normalize(None), "")


class ExpectedTest(unittest.TestCase):
    def setUp(self):
        self.reviews = verifier.load_reviews(write_json({"reviews": ROWS}))

    def test_counts_each_review_once_without_matching_across_fields(self):
        result = verifier.expected(self.reviews, *EXAMPLE)
        self.assertEqual((result["total_reviews"], result["matching_reviews"]), (4, 2))

    def test_uses_inclusive_dates_and_integer_app_ids_as_strings(self):
        result = verifier.expected(self.reviews, "431946152", "2025-01-15", "2025-01-15", "Fun Game")
        self.assertEqual((result["total_reviews"], result["matching_reviews"], result["density_percent"]), (1, 1, 100.0))

    def test_returns_null_density_and_interval_for_an_empty_range(self):
        result = verifier.expected(self.reviews, "com.example.app", "2030-01-01", "2030-12-31", "fun")
        self.assertEqual((result["total_reviews"], result["density_percent"], result["confidence_interval"]), (0, None, None))


class WilsonTest(unittest.TestCase):
    def test_matches_the_documented_example(self):
        lower, upper = verifier.wilson(5, 232)
        self.assertEqual((round(lower, 4), round(upper, 4)), (0.924, 4.945))

    def test_stays_within_0_and_100(self):
        self.assertEqual(verifier.wilson(0, 21)[0], 0.0)
        self.assertEqual(verifier.wilson(16, 16)[1], 100.0)


class LoadReviewsTest(unittest.TestCase):
    def test_rejects_a_missing_file(self):
        with self.assertRaisesRegex(verifier.VerificationError, "cannot read"):
            verifier.load_reviews("does/not/exist.json")

    def test_rejects_invalid_json(self):
        path = write_json({})
        with open(path, "w", encoding="utf-8") as handle:
            handle.write('{"reviews": [')
        with self.assertRaisesRegex(verifier.VerificationError, "not valid JSON"):
            verifier.load_reviews(path)

    def test_rejects_a_file_without_a_reviews_array(self):
        with self.assertRaisesRegex(verifier.VerificationError, "reviews array"):
            verifier.load_reviews(write_json({"items": []}))

    def test_rejects_a_row_with_missing_fields_by_position(self):
        with self.assertRaisesRegex(verifier.VerificationError, r"reviews\[1\]"):
            verifier.load_reviews(write_json({"reviews": [ROWS[0], {"content": "PRIVATE"}]}))


class MainTest(unittest.TestCase):
    def setUp(self):
        self.file = write_json({"reviews": ROWS})

    def test_passes_and_exits_zero_when_the_api_agrees(self):
        api = FakeApi(body=correct_body())
        try:
            status, out, _ = run_main(["--file", self.file, "--base-url", api.url])
        finally:
            api.close()
        self.assertEqual(status, 0)
        self.assertIn("PASS", out)
        self.assertEqual(api.requests[0]["keyword_term"], ["fun game"])

    def test_reports_a_mismatch_and_exits_one(self):
        body = correct_body()
        body["matching_reviews"] = 3
        api = FakeApi(body=body)
        try:
            status, out, _ = run_main(["--file", self.file, "--base-url", api.url])
        finally:
            api.close()
        self.assertEqual(status, 1)
        self.assertIn("FAIL", out)
        self.assertIn("matching_reviews", out)

    def test_reports_an_http_error_and_exits_two(self):
        api = FakeApi(status=400, body={"errors": {"app_id": ["is required"]}})
        try:
            status, _, err = run_main(["--file", self.file, "--base-url", api.url])
        finally:
            api.close()
        self.assertEqual(status, 2)
        self.assertIn("HTTP 400", err)

    def test_reports_a_json_answer_that_is_not_an_object_and_exits_two(self):
        api = FakeApi(body=[1, 2, 3])
        try:
            status, _, err = run_main(["--file", self.file, "--base-url", api.url])
        finally:
            api.close()
        self.assertEqual(status, 2)
        self.assertIn("did not answer with a JSON object", err)

    def test_reports_an_unavailable_server_and_exits_two(self):
        with socket.socket() as sock:
            sock.bind(("127.0.0.1", 0))
            port = sock.getsockname()[1]
        status, _, err = run_main(["--file", self.file, "--base-url", f"http://127.0.0.1:{port}"])
        self.assertEqual(status, 2)
        self.assertIn("cannot reach", err)

    def test_reports_an_invalid_file_and_exits_two(self):
        status, _, err = run_main(["--file", "does/not/exist.json"])
        self.assertEqual(status, 2)
        self.assertIn("cannot read", err)

    def test_never_prints_review_text(self):
        body = correct_body()
        body["matching_reviews"] = 0
        api = FakeApi(body=body)
        try:
            _, out, err = run_main(["--file", self.file, "--base-url", api.url])
        finally:
            api.close()
        self.assertNotIn("FUN  GAME", out + err)


if __name__ == "__main__":
    unittest.main()
