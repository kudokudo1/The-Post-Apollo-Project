"""Forest B2 // disposable loopback streaming tests; no real Ollama needed."""
from __future__ import annotations

import contextlib
import io
import json
import sys
import threading
import time
import unittest
from unittest.mock import patch
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts/forest"))
import ollama_chat_transport as chat  # noqa: E402


def packet(content="", *, done=False, message=None, **extra):
    msg = {"role": "assistant", "content": content} if message is None else message
    return (json.dumps({"message": msg, "done": done, **extra}) + "\n").encode()


class FakeOllama(BaseHTTPRequestHandler):
    response_status = 200
    header_delay = 0
    response_type = "application/x-ndjson"
    response_length_extra = None
    lines = [packet("Hello", done=False), packet(" world", done=True)]
    observed: list[tuple[str, str, dict]] = []
    observed_bytes: list[bytes] = []

    def do_POST(self):
        size = int(self.headers.get("Content-Length", "0"))
        body = self.rfile.read(size)
        try:
            parsed = json.loads(body)
        except ValueError:
            parsed = {}
        type(self).observed.append((self.command, self.path, parsed))
        type(self).observed_bytes.append(body)
        time.sleep(type(self).header_delay)
        self.send_response(type(self).response_status)
        self.send_header("Content-Type", type(self).response_type)
        if type(self).response_length_extra is not None:
            self.send_header("Content-Length", str(
                sum(map(len, type(self).lines)) + type(self).response_length_extra))
        self.end_headers()
        try:
            for line in type(self).lines:
                self.wfile.write(line)
                self.wfile.flush()
        except (BrokenPipeError, ConnectionResetError):
            pass

    def log_message(self, *args):
        pass


class TransportTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.server = ThreadingHTTPServer(("127.0.0.1", 0), FakeOllama)
        cls.thread = threading.Thread(target=cls.server.serve_forever,
                                      daemon=True)
        cls.thread.start()
        cls.endpoint = "http://127.0.0.1:%d" % cls.server.server_address[1]

    @classmethod
    def tearDownClass(cls):
        cls.server.shutdown()
        cls.server.server_close()
        cls.thread.join(timeout=2)

    def setUp(self):
        FakeOllama.response_status = 200
        FakeOllama.header_delay = 0
        FakeOllama.response_type = "application/x-ndjson"
        FakeOllama.response_length_extra = None
        FakeOllama.lines = [packet("Hello"), packet(" world", done=True)]
        FakeOllama.observed = []
        FakeOllama.observed_bytes = []

    def run_chat(self, **kwargs):
        params = dict(model="qwen3:1.7b",
                      messages=[{"role": "user", "content": "hi"}],
                      endpoint=self.endpoint)
        params.update(kwargs)
        return list(chat.stream_chat(**params))

    def test_stream_has_provisional_deltas_and_final_complete(self):
        events = self.run_chat()
        self.assertEqual([e["event"] for e in events],
                         ["STARTED", "DELTA", "DELTA", "COMPLETE"])
        self.assertEqual(events[1]["text"], "Hello")
        self.assertEqual(events[-1]["text"], "Hello world")
        self.assertEqual(events[-1]["provider"], "ollama")
        self.assertEqual(FakeOllama.observed[0][0:2], ("POST", "/api/chat"))

    def test_request_contains_only_allowed_options_and_explicit_history(self):
        self.run_chat(model="ibm/granite4:small-h", max_predict=64, num_ctx=2048,
                      messages=[{"role": "user", "content": "one"},
                                {"role": "assistant", "content": "two"},
                                {"role": "user", "content": "three"}])
        data = FakeOllama.observed[0][2]
        self.assertEqual(set(data), {"model", "messages", "stream", "options"})
        self.assertEqual(data["model"], "ibm/granite4:small-h")
        self.assertIs(data["stream"], True)
        self.assertEqual(data["options"], {"num_predict": 64, "num_ctx": 2048})
        self.assertEqual([m["content"] for m in data["messages"]],
                         ["one", "two", "three"])
        for forbidden in ("tools", "think", "system", "format", "keep_alive"):
            self.assertNotIn(forbidden, data)

    def test_prepared_request_exact_unicode_bytes_and_no_io(self):
        messages = [{"role": "user", "content": "Public café request ☀"}]
        with patch.object(chat.http.client, "HTTPConnection",
                          side_effect=AssertionError("network")):
            prepared = chat.prepare_chat_request(model="qwen3:1.7b",
                messages=messages, endpoint=self.endpoint, num_ctx=2048,
                max_predict=32)
        self.assertEqual(FakeOllama.observed, [])
        self.assertNotIn("caf", repr(prepared))
        self.assertNotIn(prepared.body_sha256, repr(prepared))
        self.assertEqual(json.loads(prepared.body)["messages"], messages)
        self.run_chat(messages=messages, num_ctx=2048, max_predict=32,
                      expected_request=prepared)
        self.assertEqual(FakeOllama.observed_bytes, [prepared.body])
        self.assertEqual(chat.hashlib.sha256(FakeOllama.observed_bytes[0]).hexdigest(),
                         prepared.body_sha256)

    def test_request_binding_mismatch_before_connect(self):
        messages = [{"role": "user", "content": "Original public input"}]
        prepared = chat.prepare_chat_request(model="qwen3:1.7b",
            messages=messages, endpoint=self.endpoint)
        messages[0]["content"] = "Changed public input"
        cases = [
            dict(messages=messages),
            dict(model="granite3.3:2b"),
            dict(num_ctx=2048),
            dict(max_predict=32),
            dict(endpoint="http://127.0.0.1:11434"),
            dict(expected_request=True),
        ]
        with patch.object(chat.http.client, "HTTPConnection",
                          side_effect=AssertionError("network")):
            for change in cases:
                params = dict(messages=[{"role": "user", "content": "Original public input"}],
                              expected_request=prepared)
                params.update(change)
                with self.subTest(fields=tuple(change)):
                    with self.assertRaisesRegex(chat.ChatRefusal, "^REQUEST_BINDING_MISMATCH$"):
                        self.run_chat(**params)
        self.assertEqual(FakeOllama.observed, [])

    def test_original_connection_loss_does_not_open_replacement(self):
        original = chat.http.client.HTTPConnection
        connects = []
        class LostConnection(original):
            def connect(self):
                connects.append(True)
                super().connect()

            def request(self, *args, **kwargs):
                # Lose the original socket inside request, after the
                # watchdog and final pre-POST check are established.
                self.sock.close()
                self.sock = None
                return super().request(*args, **kwargs)

        with patch.object(chat.http.client, "HTTPConnection", LostConnection):
            with self.assertRaisesRegex(chat.ChatRefusal, "^OLLAMA_UNAVAILABLE$"):
                self.run_chat()
        self.assertEqual(connects, [True])
        self.assertEqual(FakeOllama.observed, [])

    def test_provider_model_claim_cannot_contradict_original(self):
        for reported in ("different:latest", None, True):
            with self.subTest(reported=reported):
                FakeOllama.lines = [packet("wrong", done=True, model=reported)]
                events = []
                with self.assertRaisesRegex(chat.ChatRefusal,
                                            "^OLLAMA_RESPONSE_MODEL_MISMATCH$"):
                    events.extend(chat.stream_chat(model="qwen3:1.7b",
                        messages=[{"role": "user", "content": "hi"}],
                        endpoint=self.endpoint))
                self.assertEqual([e["event"] for e in events], ["STARTED"])
        FakeOllama.lines = [packet("good", done=True, model="qwen3:1.7b")]
        self.assertEqual(self.run_chat()[-1]["text"], "good")

    def test_reported_token_limits_refuse_before_final_packet_publication(self):
        for field, value, code in (
                ("eval_count", 33, "OLLAMA_RESPONSE_OUTPUT_LIMIT"),
                ("eval_count", True, "OLLAMA_RESPONSE_OUTPUT_LIMIT"),
                ("eval_count", -1, "OLLAMA_RESPONSE_OUTPUT_LIMIT"),
                ("prompt_eval_count", 2049, "OLLAMA_RESPONSE_CONTEXT_LIMIT"),
                ("prompt_eval_count", "2048", "OLLAMA_RESPONSE_CONTEXT_LIMIT")):
            with self.subTest(field=field, value=value):
                FakeOllama.lines = [packet("partial"), packet(" final", done=True,
                                                            **{field: value})]
                events = []
                with self.assertRaisesRegex(chat.ChatRefusal, "^" + code + "$"):
                    events.extend(chat.stream_chat(model="qwen3:1.7b",
                        messages=[{"role": "user", "content": "hi"}],
                        endpoint=self.endpoint, num_ctx=2048, max_predict=32))
                self.assertEqual([e["event"] for e in events], ["STARTED", "DELTA"])
        FakeOllama.lines = [packet("good", done=True, model="qwen3:1.7b",
                                   prompt_eval_count=2048, eval_count=32)]
        self.assertEqual(self.run_chat(num_ctx=2048, max_predict=32)[-1]["text"], "good")

    def test_original_post_recheck_can_refuse_without_prompt_release(self):
        prepared = chat.prepare_chat_request(model="qwen3:1.7b",
            messages=[{"role": "user", "content": "hi"}], endpoint=self.endpoint)
        seen = []
        def refuse(request):
            seen.append(request)
            raise chat.ChatRefusal("OWNER_HOLD")
        with self.assertRaisesRegex(chat.ChatRefusal, "^OWNER_HOLD$"):
            self.run_chat(expected_request=prepared, before_post=refuse)
        self.assertEqual(seen, [prepared])
        self.assertEqual(FakeOllama.observed, [])
        with self.assertRaisesRegex(chat.ChatRefusal, "^INVALID_POST_RECHECK_RESULT$"):
            self.run_chat(expected_request=prepared, before_post=lambda _: True)
        self.assertEqual(FakeOllama.observed, [])
        with self.assertRaisesRegex(chat.ChatRefusal, "^INVALID_POST_RECHECK$"):
            self.run_chat(before_post=lambda _: None)
        self.assertEqual(FakeOllama.observed, [])

    def test_post_recheck_uses_exact_request_and_rechecks_stop(self):
        prepared = chat.prepare_chat_request(model="qwen3:1.7b",
            messages=[{"role": "user", "content": "hi"}], endpoint=self.endpoint)
        stop = threading.Event()
        def cancel(request):
            self.assertEqual(request, prepared)
            stop.set()
        with self.assertRaisesRegex(chat.ChatRefusal, "^OLLAMA_CANCELLED$"):
            self.run_chat(expected_request=prepared, before_post=cancel,
                          cancel_event=stop)
        self.assertEqual(FakeOllama.observed, [])
        seen = []
        self.assertEqual(self.run_chat(expected_request=prepared,
            before_post=seen.append)[-1]["event"], "COMPLETE")
        self.assertEqual(seen, [prepared])
        self.assertEqual(FakeOllama.observed_bytes, [prepared.body])

    def test_no_network_for_bad_model_prompt_or_history(self):
        cases = [
            dict(model="bad model"), dict(model="../../bad"),
            dict(messages=[]),
            dict(messages=[{"role": "assistant", "content": "x"}]),
            dict(messages=[{"role": "system", "content": "act"}]),
            dict(messages=[{"role": "user", "content": "a", "tools": []}]),
            dict(messages=[{"role": "user", "content": "x" * 4097}]),
            dict(messages=[{"role": "user", "content": "\x00"}]),
            dict(messages=[{"role": "user", "content": "\ud800"}]),
            dict(max_predict=0), dict(max_predict=True), dict(max_predict=513),
            dict(num_ctx=256), dict(num_ctx="4096"),
        ]
        for case in cases:
            with self.subTest(case=str(case)[:60]):
                with self.assertRaises(chat.ChatRefusal):
                    self.run_chat(**case)
        self.assertEqual(FakeOllama.observed, [])

    def test_endpoint_stays_loopback_and_rejects_redirect_host(self):
        for endpoint in ("http://example.com:11434",
                         "http://0.0.0.0:11434",
                         "http://localhost.evil.com:11434",
                         "https://127.0.0.1:11434",
                         "http://127.0.0.1:11434/api/chat"):
            with self.subTest(endpoint=endpoint):
                with self.assertRaises(chat.ChatRefusal):
                    self.run_chat(endpoint=endpoint)
        self.assertEqual(FakeOllama.observed, [])

    def test_http_error_and_redirect_fail_without_inference_retry(self):
        for status in (302, 404, 500):
            FakeOllama.response_status = status
            with self.subTest(status=status):
                with self.assertRaisesRegex(chat.ChatRefusal, "OLLAMA_HTTP_ERROR"):
                    self.run_chat()
        self.assertEqual(len(FakeOllama.observed), 3)

    def test_refuses_invalid_content_type(self):
        FakeOllama.response_type = "text/html"
        with self.assertRaisesRegex(chat.ChatRefusal,
                                    "OLLAMA_STREAM_CONTENT_TYPE"):
            self.run_chat()

    def test_accepts_json_stream_content_type(self):
        FakeOllama.response_type = "application/json; charset=utf-8"
        self.assertEqual(self.run_chat()[-1]["text"], "Hello world")

    def test_rejects_truncated_stream_without_complete(self):
        FakeOllama.lines = [packet("Partial", done=False)]
        events = []
        with self.assertRaisesRegex(chat.ChatRefusal,
                                    "OLLAMA_STREAM_TRUNCATED"):
            for event in chat.stream_chat(
                    model="qwen3:1.7b",
                    messages=[{"role": "user", "content": "hi"}],
                    endpoint=self.endpoint):
                events.append(event)
        self.assertEqual(events[-1]["event"], "DELTA")
        self.assertNotIn("COMPLETE", [e["event"] for e in events])

    def test_done_refuses_any_trailing_response_body(self):
        for extra in (packet("late"), packet("again", done=True), b"\n", b"x"):
            FakeOllama.lines = [packet("original", done=True), extra]
            events = []
            with self.subTest(extra=extra), self.assertRaisesRegex(
                    chat.ChatRefusal, "^OLLAMA_STREAM_AFTER_DONE$"):
                events.extend(chat.stream_chat(model="qwen3:1.7b",
                    messages=[{"role": "user", "content": "hi"}],
                    endpoint=self.endpoint))
            self.assertEqual([e["event"] for e in events], ["STARTED", "DELTA"])

    def test_done_requires_complete_declared_content_length(self):
        FakeOllama.lines = [packet("original", done=True)]
        FakeOllama.response_length_extra = 1
        with self.assertRaisesRegex(chat.ChatRefusal, "^OLLAMA_STREAM_TRUNCATED$"):
            self.run_chat()
        FakeOllama.response_length_extra = 0
        self.assertEqual(self.run_chat()[-1]["event"], "COMPLETE")

    def test_done_requires_chunked_termination(self):
        class Chunked(FakeOllama):
            protocol_version = "HTTP/1.1"
            finish = False

            def do_POST(self):
                self.rfile.read(int(self.headers["Content-Length"]))
                self.send_response(200)
                self.send_header("Content-Type", "application/x-ndjson")
                self.send_header("Transfer-Encoding", "chunked")
                self.end_headers()
                data = packet("original", done=True)
                self.wfile.write(("%x\r\n" % len(data)).encode() + data + b"\r\n")
                if type(self).finish:
                    self.wfile.write(b"0\r\n\r\n")
                self.wfile.flush()
                self.close_connection = True

        server = ThreadingHTTPServer(("127.0.0.1", 0), Chunked)
        serving = threading.Thread(target=server.serve_forever, daemon=True)
        serving.start()
        endpoint = "http://127.0.0.1:%d" % server.server_address[1]
        try:
            with self.assertRaises(chat.ChatRefusal):
                self.run_chat(endpoint=endpoint)
            Chunked.finish = True
            self.assertEqual(self.run_chat(endpoint=endpoint)[-1]["event"], "COMPLETE")
        finally:
            server.shutdown()
            server.server_close()
            serving.join(2)

    def test_rejects_tool_call_even_when_server_ignores_disabled_tools(self):
        FakeOllama.lines = [packet(message={
            "role": "assistant", "content": "",
            "tool_calls": [{"function": {"name": "exec"}}],
        }, done=True)]
        with self.assertRaisesRegex(chat.ChatRefusal,
                                    "OLLAMA_TOOLS_UNAUTHORIZED"):
            self.run_chat()

    def test_rejects_empty_thinking_only_response(self):
        FakeOllama.lines = [packet(message={
            "role": "assistant", "content": "", "thinking": "private trace",
        }, done=True)]
        with self.assertRaisesRegex(chat.ChatRefusal, "OLLAMA_EMPTY_RESPONSE"):
            self.run_chat()

    def test_thinking_field_never_leaks_to_events(self):
        FakeOllama.lines = [
            packet("Hi", message={"role": "assistant", "content": "Hi",
                                  "thinking": "private internal trace"},
                   done=True)]
        response = json.dumps(self.run_chat())
        self.assertNotIn("private internal trace", response)
        self.assertIn("Hi", response)

    def test_refuses_invalid_json_duplicate_fields_and_nan(self):
        for line in (b"garbage\n", b'{"done":false,"done":true}\n',
                     b'{"done":NaN}\n', b"\xff\n"):
            with self.subTest(line=line[:30]):
                FakeOllama.lines = [line]
                with self.assertRaisesRegex(chat.ChatRefusal,
                                            "INVALID_STREAM_JSON"):
                    self.run_chat()

    def test_refuses_missing_done_wrong_role_and_non_text_content(self):
        for line in (b'{"message":{"role":"assistant","content":"Hi"}}\n',
                     packet("x", message={"role": "system", "content": "x"}),
                     packet("x", message={"role": "assistant", "content": 25})):
            with self.subTest(line=line[:30]):
                FakeOllama.lines = [line]
                with self.assertRaisesRegex(chat.ChatRefusal,
                                            "OLLAMA_STREAM_SCHEMA"):
                    self.run_chat()

    def test_refuses_oversize_line_or_total_response(self):
        FakeOllama.lines = [b"x" * (chat.MAX_CHUNK_BYTES + 4) + b"\n"]
        with self.assertRaisesRegex(chat.ChatRefusal,
                                    "OLLAMA_STREAM_LINE_LIMIT"):
            self.run_chat()
        FakeOllama.lines = [
            packet("a" * 3000) for _ in range(15)
        ] + [packet(done=True)]
        with self.assertRaisesRegex(chat.ChatRefusal,
                                    "OLLAMA_OUTPUT_TOO_LARGE"):
            self.run_chat()

    def test_success_requires_real_done_not_just_a_server_close(self):
        FakeOllama.lines = []
        with self.assertRaisesRegex(chat.ChatRefusal,
                                    "OLLAMA_STREAM_TRUNCATED"):
            self.run_chat()

    def test_generator_can_be_cancelled_without_complete(self):
        generator = chat.stream_chat(
            model="qwen3:1.7b",
            messages=[{"role": "user", "content": "hi"}],
            endpoint=self.endpoint)
        self.assertEqual(next(generator)["event"], "STARTED")
        generator.close()
        self.assertEqual(len(FakeOllama.observed), 1)

    def test_pre_cancelled_or_invalid_event_never_dispatches(self):
        token = threading.Event()
        token.set()
        with self.assertRaisesRegex(chat.ChatRefusal, "OLLAMA_CANCELLED"):
            self.run_chat(cancel_event=token)
        with self.assertRaisesRegex(chat.ChatRefusal, "INVALID_CANCEL_EVENT"):
            self.run_chat(cancel_event=True)
        self.assertEqual(FakeOllama.observed, [])

    def _stalled_exchange(self, *, headers, cancel, owner_seconds=None, done=False,
                          expected_code=None):
        reached = threading.Event()
        release = threading.Event()
        token = threading.Event()
        events = []
        errors = []

        class Stalled(FakeOllama):
            def do_POST(self):
                self.rfile.read(int(self.headers["Content-Length"]))
                try:
                    if headers:
                        self.send_response(200)
                        self.send_header("Content-Type", "application/x-ndjson")
                        self.end_headers()
                        self.wfile.write(packet("partial", done=done))
                        if not done:
                            self.wfile.write(b'{"message":')
                        self.wfile.flush()
                    reached.set()
                    release.wait(5)
                except OSError:
                    pass

        server = ThreadingHTTPServer(("127.0.0.1", 0), Stalled)
        serving = threading.Thread(target=server.serve_forever, daemon=True)
        serving.start()
        endpoint = "http://127.0.0.1:%d" % server.server_address[1]

        def consume():
            try:
                args = dict(model="qwen3:1.7b", endpoint=endpoint,
                            messages=[{"role": "user", "content": "public fixture"}])
                owner = {}
                if owner_seconds is not None:
                    owner = dict(expected_request=chat.prepare_chat_request(**args),
                                 owner_deadline_ns=time.monotonic_ns() +
                                 int(owner_seconds * 1_000_000_000))
                events.extend(chat.stream_chat(**args, cancel_event=token, **owner))
            except Exception as exc:
                errors.append(exc)

        worker = threading.Thread(target=consume, daemon=True)
        try:
            worker.start()
            self.assertTrue(reached.wait(2), "fixture did not receive request")
            if cancel:
                token.set()
            worker.join(2)
            self.assertFalse(worker.is_alive(), "blocked exchange not interrupted")
            self.assertEqual(len(errors), 1)
            self.assertIsInstance(errors[0], chat.ChatRefusal)
            self.assertEqual(errors[0].code, expected_code or (
                "OLLAMA_CANCELLED" if cancel else "OLLAMA_STREAM_DEADLINE"))
            self.assertNotIn("COMPLETE", [e["event"] for e in events])
        finally:
            release.set()
            worker.join(7)
            server.shutdown()
            server.server_close()
            serving.join(2)

    def test_cold_model_first_reply_can_exceed_connect_timeout(self):
        # Actual loopback HTTP: the server accepts the original request and
        # delays response headers beyond the real six-second connect budget.
        FakeOllama.header_delay = 7
        args = dict(model="qwen3:1.7b",
                    messages=[{"role": "user", "content": "hi"}],
                    endpoint=self.endpoint)
        prepared = chat.prepare_chat_request(**args)
        with patch.object(chat, "TOTAL_SECONDS", 15):
            events = self.run_chat(expected_request=prepared,
                owner_deadline_ns=time.monotonic_ns()+15_000_000_000)
        self.assertEqual(events[-1]["event"], "COMPLETE")
        self.assertEqual(events[-1]["text"], "Hello world")
        self.assertEqual(FakeOllama.observed_bytes, [prepared.body])

    def test_response_idle_timeout_still_refuses_stalled_headers(self):
        with patch.object(chat, "READ_IDLE_TIMEOUT", 0.25):
            self._stalled_exchange(headers=False, cancel=False,
                                   expected_code="OLLAMA_TIMEOUT")

    def test_owner_deadline_interrupts_cold_model_before_headers(self):
        self._stalled_exchange(headers=False, cancel=False, owner_seconds=0.5)

    def test_cancel_interrupts_wait_for_headers(self):
        self._stalled_exchange(headers=False, cancel=True)

    def test_cancel_interrupts_partial_line(self):
        self._stalled_exchange(headers=True, cancel=True)
        # A separate operation must still succeed.
        self.assertEqual(self.run_chat()[-1]["event"], "COMPLETE")

    def test_deadline_interrupts_blocked_read_before_socket_timeout(self):
        with patch.object(chat, "TOTAL_SECONDS", 0.5):
            self._stalled_exchange(headers=True, cancel=False)

    def test_owner_deadline_interrupts_blocked_read(self):
        self._stalled_exchange(headers=True, cancel=False, owner_seconds=0.5)

    def test_done_without_response_end_still_obeys_original_deadline(self):
        self._stalled_exchange(headers=True, cancel=False, owner_seconds=0.5, done=True)

    def test_owner_deadline_cannot_extend_transport_ceiling(self):
        with patch.object(chat, "TOTAL_SECONDS", 0.5):
            self._stalled_exchange(headers=True, cancel=False, owner_seconds=60)

    def test_owner_deadline_rejects_expired_or_invalid_before_connect(self):
        prepared = chat.prepare_chat_request(model="qwen3:1.7b",
            messages=[{"role": "user", "content": "hi"}], endpoint=self.endpoint)
        with patch.object(chat.http.client, "HTTPConnection",
                          side_effect=AssertionError("network")):
            for bad in (True, 0, -1, 1.0, 2**63, "100"):
                with self.subTest(bad=bad), self.assertRaisesRegex(
                        chat.ChatRefusal, "^INVALID_OWNER_DEADLINE$"):
                    self.run_chat(expected_request=prepared, owner_deadline_ns=bad)
            with self.assertRaisesRegex(chat.ChatRefusal, "^INVALID_OWNER_DEADLINE$"):
                self.run_chat(owner_deadline_ns=time.monotonic_ns()+1_000_000_000)
            with self.assertRaisesRegex(chat.ChatRefusal, "^OLLAMA_STREAM_DEADLINE$"):
                self.run_chat(expected_request=prepared,
                              owner_deadline_ns=time.monotonic_ns())
        self.assertEqual(FakeOllama.observed, [])

    def test_original_owner_deadline_is_rechecked_after_post_hook(self):
        prepared = chat.prepare_chat_request(model="qwen3:1.7b",
            messages=[{"role": "user", "content": "hi"}], endpoint=self.endpoint)
        now = time.monotonic_ns()
        deadline = now + 1_000_000_000
        current = [now]
        def expire(request):
            self.assertEqual(request, prepared)
            current[0] = deadline
        with patch.object(chat.time, "monotonic_ns", side_effect=lambda: current[0]):
            with self.assertRaisesRegex(chat.ChatRefusal, "^OLLAMA_STREAM_DEADLINE$"):
                self.run_chat(expected_request=prepared, owner_deadline_ns=deadline,
                              before_post=expire)
        self.assertEqual(FakeOllama.observed, [])

    def test_cancel_after_delta_prevents_complete(self):
        token = threading.Event()
        generator = chat.stream_chat(
            model="qwen3:1.7b",
            messages=[{"role": "user", "content": "hi"}],
            endpoint=self.endpoint, cancel_event=token)
        try:
            self.assertEqual(next(generator)["event"], "STARTED")
            self.assertEqual(next(generator)["event"], "DELTA")
            token.set()
            with self.assertRaisesRegex(chat.ChatRefusal, "OLLAMA_CANCELLED"):
                next(generator)
        finally:
            generator.close()

    def test_stop_isolates_overlapping_chunked_exchanges(self):
        # Both requests use one server and one model. Distinct connections
        # and host-owned tokens are the only cancellation boundary here.
        tokens = {key: threading.Event() for key in ("A", "B")}
        received = {key: threading.Event() for key in tokens}
        started = {key: threading.Event() for key in tokens}
        release = threading.Event()
        events = {key: [] for key in tokens}
        errors = {key: [] for key in tokens}

        class Chunked(FakeOllama):
            protocol_version = "HTTP/1.1"

            def do_POST(self):
                data = json.loads(self.rfile.read(
                    int(self.headers["Content-Length"])))
                key = data["messages"][-1]["content"]

                def chunk(data):
                    self.wfile.write(("%x\r\n" % len(data)).encode()
                                     + data + b"\r\n")
                    self.wfile.flush()

                try:
                    self.send_response(200)
                    self.send_header("Content-Type", "application/x-ndjson")
                    self.send_header("Transfer-Encoding", "chunked")
                    self.end_headers()
                    chunk(packet(key + " partial"))
                    received[key].set()
                    if release.wait(5):
                        chunk(packet(" complete", done=True))
                        self.wfile.write(b"0\r\n\r\n")
                        self.wfile.flush()
                except OSError:
                    pass
                finally:
                    self.close_connection = True

        server = ThreadingHTTPServer(("127.0.0.1", 0), Chunked)
        serving = threading.Thread(target=server.serve_forever, daemon=True)
        serving.start()
        endpoint = "http://127.0.0.1:%d" % server.server_address[1]

        def consume(key):
            try:
                for event in chat.stream_chat(
                        model="qwen3:1.7b", endpoint=endpoint,
                        messages=[{"role": "user", "content": key}],
                        cancel_event=tokens[key]):
                    events[key].append(event)
                    if event["event"] == "DELTA":
                        started[key].set()
            except Exception as exc:
                errors[key].append(exc)

        workers = {key: threading.Thread(target=consume, args=(key,),
                                         daemon=True) for key in tokens}
        before = {t.ident for t in threading.enumerate()
                  if t.name == "forest-b2-watch"}
        try:
            for worker in workers.values():
                worker.start()
            for key in tokens:
                self.assertTrue(received[key].wait(2))
                self.assertTrue(started[key].wait(2))
            tokens["A"].set()
            workers["A"].join(2)
            self.assertFalse(workers["A"].is_alive())
            self.assertEqual(len(errors["A"]), 1)
            self.assertIsInstance(errors["A"][0], chat.ChatRefusal)
            self.assertEqual(errors["A"][0].code, "OLLAMA_CANCELLED")
            self.assertNotIn("COMPLETE", [e["event"] for e in events["A"]])
            self.assertTrue(workers["B"].is_alive())
            self.assertFalse(tokens["B"].is_set())
            release.set()
            workers["B"].join(2)
            self.assertFalse(workers["B"].is_alive())
            self.assertEqual(errors["B"], [])
            self.assertEqual(events["B"][-1]["text"], "B partial complete")
            self.assertEqual(events["B"][-1]["event"], "COMPLETE")
            after = {t.ident for t in threading.enumerate()
                     if t.name == "forest-b2-watch"}
            self.assertEqual(after, before)
        finally:
            release.set()
            for worker in workers.values():
                if worker.ident is not None:
                    worker.join(7)
            server.shutdown()
            server.server_close()
            serving.join(2)

    def test_cancel_after_final_packet_delta_prevents_complete(self):
        FakeOllama.lines = [packet("final", done=True)]
        token = threading.Event()
        generator = chat.stream_chat(
            model="qwen3:1.7b",
            messages=[{"role": "user", "content": "hi"}],
            endpoint=self.endpoint, cancel_event=token)
        try:
            self.assertEqual(next(generator)["event"], "STARTED")
            self.assertEqual(next(generator)["event"], "DELTA")
            token.set()
            with self.assertRaisesRegex(chat.ChatRefusal, "OLLAMA_CANCELLED"):
                next(generator)
        finally:
            generator.close()

    def test_cli_streams_json_and_does_not_require_user_files(self):
        input_stream = io.StringIO("hello")
        output_stream = io.StringIO()
        with contextlib.redirect_stdout(output_stream):
            previous_stdin = sys.stdin
            try:
                sys.stdin = input_stream
                code = chat.main(["chat", "--model", "qwen3:1.7b",
                                  "--prompt-stdin", "--endpoint", self.endpoint])
            finally:
                sys.stdin = previous_stdin
        events = [json.loads(s) for s in output_stream.getvalue().splitlines()]
        self.assertEqual(code, 0)
        self.assertEqual(events[-1]["event"], "COMPLETE")
        self.assertEqual(events[-1]["text"], "Hello world")


if __name__ == "__main__":
    unittest.main()
