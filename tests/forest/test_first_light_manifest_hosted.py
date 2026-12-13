"""Offline R10b tests: only injected HTTP response objects, no live GET."""
import hashlib
import io
import json
from pathlib import Path
import sys
import time
import unittest
from unittest.mock import Mock, patch

sys.path.insert(0, str(Path(__file__).resolve().parent))
import first_light_manifest_hosted as hosted
import first_light_stage1 as stage
from test_first_light_manifest_evidence import fixture

class Response:
    def __init__(self, body, headers=None, status=200):
        self.status = status
        self.fp = io.BytesIO(body)
        self.headers = headers if headers is not None else [
            ("Content-Length", str(len(body)))]
        self.closed = False
    def getheaders(self):
        return self.headers
    def close(self):
        self.closed = True
        self.fp.close()

class HostedTests(unittest.TestCase):
    def setUp(self):
        guard = patch("socket.create_connection", side_effect=AssertionError("live network"))
        guard.start()
        self.addCleanup(guard.stop)
        guard = patch("socket.getaddrinfo", side_effect=AssertionError("live DNS"))
        guard.start()
        self.addCleanup(guard.stop)

    def run_response(self, response):
        conn = Mock()
        conn.getresponse.return_value = response
        with patch.object(hosted.http.client, "HTTPSConnection", return_value=conn) as factory:
            try:
                return hosted.diagnostic(time.monotonic()+10)
            finally:
                factory.assert_called_once()
                self.assertEqual(factory.call_args.args, ("registry.ollama.ai",))
                conn.connect.assert_called_once()
                conn.request.assert_called_once()
                self.assertEqual(conn.request.call_args.args,
                                 ("GET", "/v2/library/granite3.3/manifests/2b"))
                self.assertEqual(conn.request.call_args.kwargs["headers"]["Connection"], "close")
                self.assertEqual(conn.request.call_args.kwargs["headers"]["Accept-Encoding"], "identity")
                conn.close.assert_called_once()
                self.assertTrue(response.closed)

    def test_pinned_report_redacted(self):
        obj = fixture()
        obj["layers"][0]["name"] = "private-fixture-marker"
        raw = json.dumps(obj).encode()
        with patch.object(stage, "MANIFEST_SHA", hashlib.sha256(raw).hexdigest()):
            report = self.run_response(Response(raw))
        self.assertEqual(report["original_refusal"], "BLOB_DESCRIPTOR_KEYS")
        self.assertNotIn("private-fixture-marker", json.dumps(report))
        self.assertNotIn("sha256:", json.dumps(report))

    def test_pin_before_parser(self):
        with patch.object(hosted.evidence.json, "loads", side_effect=AssertionError("parsed")):
            with self.assertRaisesRegex(stage.Hold, "MANIFEST_DIGEST"):
                self.run_response(Response(b"not pinned"))

    def test_framing_and_status_refusal(self):
        for status, headers, body, reason in [
            (302, [("Location","https://example.invalid/")], b"", "HTTP_REFUSED"),
            (401, [], b"", "HTTP_REFUSED"),
            (200, [("Content-Length","2"),("Content-Length","2")], b"ab", "FRAMING"),
            (200, [("Transfer-Encoding","chunked"),("Content-Length","2")], b"ab", "FRAMING"),
            (200, [], b"ab", "FRAMING"),
            (200, [("Content-Length","2"),("Content-Encoding","gzip")], b"ab", "CONTENT_ENCODING"),
            (200, [("Content-Length","0")], b"", "CONTENT_LENGTH"),
            (200, [("Content-Length","65537")], b"ab", "CONTENT_LENGTH"),
            (200, [("Content-Length","+2")], b"ab", "CONTENT_LENGTH"),
            (200, [("Content-Length","3")], b"ab", "INCOMPLETE"),
            (200, [("Content-Length","2")], b"abc", "TRAILING_BYTES"),
        ]:
            with self.subTest(reason=reason):
                with self.assertRaisesRegex(hosted.DiagnosticHold, reason):
                    self.run_response(Response(body, headers, status))

    def test_cap_and_deadline(self):
        body = b"x"*stage.MANIFEST_LIMIT
        self.assertEqual(hosted.read_body(Response(body),time.monotonic()+1),body)
        with self.assertRaisesRegex(hosted.DiagnosticHold, "DEADLINE"):
            hosted.read_body(Response(b"x"),time.monotonic()-1)
        with patch.object(hosted.http.client, "HTTPSConnection") as factory:
            with self.assertRaisesRegex(hosted.DiagnosticHold, "DEADLINE"):
                hosted.diagnostic(time.monotonic()-1)
            factory.assert_not_called()

    def test_scope_refuses_before_connection(self):
        with patch.object(hosted, "preflight", side_effect=hosted.DiagnosticHold("SCOPE")), \
             patch.object(hosted, "diagnostic") as run, patch("builtins.print") as output:
            self.assertEqual(hosted.main(),2)
            run.assert_not_called()
            output.assert_called_once_with("R10_MANIFEST_HOLD SCOPE",flush=True)

if __name__ == "__main__":
    unittest.main()
