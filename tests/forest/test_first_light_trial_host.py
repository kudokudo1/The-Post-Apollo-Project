"""Actual FL3 owner host with disposable transports; no installed model."""
import hashlib
import json
import os
import socket
import struct
import sqlite3
import subprocess
import tempfile
import sys
import threading
import unittest
from dataclasses import replace
from http.server import ThreadingHTTPServer
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts/forest"))
import first_light_trial_host as fl
from ollama_chat_transport import stream_chat
from runtime_events_r3 import RuntimeEventRefusal
from recovery_inspect_b4d import ForestLocalRecoveryInspector
from recovery_outbox_expectation_b4g import ForestOutboxExpectationInspector
from session_journal_v0 import ForestSessionJournal
import turn_bridge_b3 as b3
from test_ollama_chat_transport import FakeOllama, packet


class FirstLightHostTests(unittest.TestCase):
    def peer(self, lines):
        class Peer(FakeOllama):
            pass
        Peer.lines = lines
        Peer.observed = []
        server = ThreadingHTTPServer(("127.0.0.1", 0), Peer)
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()

        def close():
            server.shutdown()
            server.server_close()
            thread.join(timeout=2)
        self.addCleanup(close)
        endpoint = "http://127.0.0.1:%d" % server.server_address[1]
        Peer.fixture_endpoint = endpoint
        Peer.observed_bytes = []

        def transport(**kw):
            # Only the test adapter substitutes the ephemeral peer endpoint.
            # Actual B2 encoding/streaming is exercised, not native custody.
            kw["endpoint"] = endpoint
            yield from stream_chat(**kw)
        return Peer, transport

    def test_cherry_profile_uses_exact_model_through_transport_and_journal(self):
        # Real HTTP framing and canonical journal; disposable response only.
        profile = fl.CHERRY_DESKTOP_PROFILE
        peer, transport = self.peer([packet("READY.", done=True, model=profile.model)])
        host = fl.FirstLightTrialHost(test_transport=transport, profile=profile)
        try:
            op = host.submit(fl.PROMPT)
            frames = list(host.run_internal())
            self.assertEqual(frames[-1].payload["text"], "READY.")
            self.assertEqual(host.local_outcome(), "COMMITTED_LOCAL")
            self.assertIs(host.local_commit_reference().operation, op)
            self.assertEqual(peer.observed, [("POST", "/api/chat", {
                "model": "Cherry:Tree", "messages": [{"role": "user", "content": fl.PROMPT}],
                "stream": True, "options": {"num_ctx": 4096, "num_predict": 32}})])
            self.assertEqual(host._db.execute(
                "SELECT model_key FROM forest_attempts_b3").fetchall(), [("Cherry:Tree",)])
            self.assertEqual(host._db.execute(
                "SELECT model_key FROM forest_turns WHERE role='assistant'").fetchall(),
                [("Cherry:Tree",)])
            plan = host._successor_plan(fl.FOLLOWUP_PROMPTS[0])
            self.assertEqual(json.loads(plan.request.body)["model"], "Cherry:Tree")
            self.assertEqual(json.loads(plan.request.body)["options"]["num_ctx"], 4096)
            host.submit_next(fl.FOLLOWUP_PROMPTS[0])
            list(host.run_internal())
            self.assertEqual(host.local_commit_reference().committed_revision, 4)
            self.assertEqual(peer.observed_bytes[-1], plan.request.body)
        finally:
            host.close()

    def test_cherry_profile_rejects_granite_provider_claim(self):
        peer, transport = self.peer([packet("READY.", done=True, model=fl.MODEL)])
        host = fl.FirstLightTrialHost(test_transport=transport,
                                      profile=fl.CHERRY_DESKTOP_PROFILE)
        try:
            host.submit(fl.PROMPT)
            list(host.run_internal())
            self.assertIsNone(host.local_commit_reference())
            self.assertNotEqual(host.local_outcome(), "COMMITTED_LOCAL")
            self.assertEqual(len(peer.observed), 1)
        finally:
            host.close()

    def test_cherry_profile_does_not_inherit_hosted_authority(self):
        with patch.object(fl.sqlite3, "connect", side_effect=AssertionError("storage")), \
             patch.object(fl, "stream_chat", side_effect=AssertionError("network")):
            with self.assertRaisesRegex(fl.FirstLightRefusal, "TRIAL_PROFILE_UNAVAILABLE"):
                fl.RealLocalTrialHost(profile=replace(fl.CHERRY_DESKTOP_PROFILE))
            with self.assertRaisesRegex(fl.FirstLightRefusal, "HOSTED_ADMISSION_CHANNEL_REFUSED"):
                fl.RealLocalTrialHost(profile=fl.CHERRY_DESKTOP_PROFILE,
                    hosted_admission=object.__new__(fl.HostedOriginalAdmission))
            host = fl.RealLocalTrialHost(endpoint=fl.ENDPOINT,
                                          profile=fl.CHERRY_DESKTOP_PROFILE)
            with self.assertRaisesRegex(fl.FirstLightRefusal, "PUBLIC_MODEL_MISMATCH"):
                host.stage_submission(fl.MODEL, fl.PROMPT)
            with self.assertRaisesRegex(fl.FirstLightRefusal, "NATIVE_ADMISSION_HOLD"):
                host.stage_submission("Cherry:Tree", fl.PROMPT)
            self.assertIsNone(host._db)
            self.assertIsNone(host._prepared)
            self.assertEqual(host.close(), "UNKNOWN_HOLD")

    def test_real_owner_seam_holds_before_storage_or_network(self):
        with patch.object(fl.sqlite3, "connect", side_effect=AssertionError("storage")), \
             patch.object(fl, "stream_chat", side_effect=AssertionError("network")):
            host = fl.RealLocalTrialHost(endpoint="http://127.0.0.1:22114")
            with self.assertRaisesRegex(fl.FirstLightRefusal, "^PUBLIC_MODEL_MISMATCH$"):
                host.stage_submission("another-model", fl.PROMPT)
            with self.assertRaisesRegex(fl.FirstLightRefusal, "^PUBLIC_INPUT_MISMATCH$"):
                host.stage_submission(fl.MODEL, "different input")
            with self.assertRaisesRegex(fl.FirstLightRefusal, "^NATIVE_ADMISSION_HOLD$"):
                host.stage_submission(fl.MODEL, fl.PROMPT)
            with self.assertRaisesRegex(fl.FirstLightRefusal, "^NATIVE_ADMISSION_HOLD$"):
                host.submit(fl.PROMPT)
            with self.assertRaisesRegex(fl.FirstLightRefusal, "^NATIVE_ADMISSION_HOLD$"):
                list(host._native_stream())
            self.assertIsNone(host._prepared)
            self.assertIsNone(host._db)
            self.assertEqual(host.phase, "IDLE")
            self.assertEqual(host.close(), "UNKNOWN_HOLD")

    def test_hosted_channel_rejects_untrusted_parent_and_fake_admission(self):
        left, right = socket.socketpair(socket.AF_UNIX, socket.SOCK_SEQPACKET)
        with left, right:
            for endpoint in (left, right):
                endpoint.setsockopt(socket.SOL_SOCKET, socket.SO_PASSCRED, 1)
            with self.assertRaises(fl.FirstLightRefusal):
                fl.HostedOriginalAdmission(control=left, original_token="a"*32,
                    owner_deadline_ns=fl.time.monotonic_ns()+30_000_000_000)
            for fake in (True, object(), lambda: True):
                with self.assertRaisesRegex(fl.FirstLightRefusal, "HOSTED_ADMISSION_CHANNEL_REFUSED"):
                    fl.RealLocalTrialHost(hosted_admission=fake)

    def test_hosted_autobind_accepts_only_original_peer_name_shape(self):
        self.assertTrue(fl._hosted_peer_name(""))
        self.assertTrue(fl._hosted_peer_name(b"\x001a2b3"))
        for name in ("/run/foreign.sock", b"/run/foreign.sock", b"\x00foreign",
                     b"\x00ABCDE", b"\x001234", b"\x00123456", b"\x0012345\0",
                     None, b"", "\x0012345"):
            with self.subTest(name=name):
                self.assertFalse(fl._hosted_peer_name(name))

        child, supervisor = socket.socketpair(socket.AF_UNIX, socket.SOCK_SEQPACKET)
        with child, supervisor:
            for endpoint in (child, supervisor):
                endpoint.setsockopt(socket.SOL_SOCKET, socket.SO_PASSCRED, 1)
            self.assertEqual(child.getpeername(), "")
            end = fl.time.monotonic_ns() + 5_000_000_000
            prepared = fl.prepare_chat_request(model=fl.MODEL,
                messages=[{"role": "user", "content": fl.PROMPT}],
                endpoint=fl.ENDPOINT, num_ctx=fl.NUM_CTX, max_predict=fl.MAX_PREDICT)
            token = "a"*32
            frame = fl._HOSTED_FRAME.pack(fl._HOSTED_ARM, bytes.fromhex(token),
                bytes.fromhex(prepared.body_sha256), end, bytes(16), bytes(16))
            supervisor.send(frame)
            self.assertEqual(child.getsockname(), "")
            self.assertRegex(child.getpeername(), rb"^\x00[0-9a-f]{5}$")
            self.assertEqual(child.getpeername(), supervisor.getsockname())
            # Simulate only the child-side credential transition and parent
            # relationship, not kernel SO_PEERCRED or message credentials.
            # A nonroot test runner must still be rejected as an issuer.
            sender = (os.getpid(), os.getuid(), os.getgid())
            with patch.object(fl.os, "getppid", return_value=sender[0]), \
                 patch.object(fl.os, "getuid", return_value=31001), \
                 patch.object(fl.os, "geteuid", return_value=31001), \
                 patch.object(fl.os, "getresuid", return_value=(31001,)*3), \
                 patch.object(fl.os, "getgid", return_value=31002), \
                 patch.object(fl.os, "getresgid", return_value=(31002,)*3), \
                 patch.object(fl.os, "getgroups", return_value=[]):
                if sender[1:] == (0, 0):
                    admission = fl.HostedOriginalAdmission(control=child,
                        original_token=token, owner_deadline_ns=end)
                    admission.arm(prepared, end)
                    admission.require_current()
                    admission.close()
                else:
                    with self.assertRaisesRegex(fl.FirstLightRefusal,
                                                "HOSTED_ADMISSION_SUPERVISOR_REFUSED"):
                        fl.HostedOriginalAdmission(control=child,
                            original_token=token, owner_deadline_ns=end)
                    self.assertEqual(fl._hosted_receive(child, end, sender), frame)
            # No actual grant, provider execution or native authorization.

    def test_hosted_refuses_already_bound_client_endpoint(self):
        child, supervisor = socket.socketpair(socket.AF_UNIX, socket.SOCK_SEQPACKET)
        with child, supervisor:
            for endpoint in (child, supervisor):
                endpoint.setsockopt(socket.SOL_SOCKET, socket.SO_PASSCRED, 1)
            child.send(b"unexpected")
            self.assertNotEqual(child.getsockname(), "")
            with self.assertRaisesRegex(fl.FirstLightRefusal,
                                        "HOSTED_ADMISSION_CHANNEL_REFUSED"):
                fl.HostedOriginalAdmission(control=child, original_token="a"*32,
                    owner_deadline_ns=fl.time.monotonic_ns()+5_000_000_000)

    def test_actual_kernel_message_credentials_and_descriptor_refusal(self):
        left, right = socket.socketpair(socket.AF_UNIX, socket.SOCK_SEQPACKET)
        with left, right:
            right.setsockopt(socket.SOL_SOCKET, socket.SO_PASSCRED, 1)
            sender = (os.getpid(), os.getuid(), os.getgid())
            end = fl.time.monotonic_ns() + 5_000_000_000
            frame = b"x"*fl._HOSTED_FRAME.size
            left.send(frame)
            self.assertEqual(fl._hosted_receive(right, end, sender), frame)
            left.send(frame)
            with self.assertRaises(fl.FirstLightRefusal):
                fl._hosted_receive(right, end, (sender[0]+1, *sender[1:]))
            left.send(frame+b"x")
            with self.assertRaises(fl.FirstLightRefusal):
                fl._hosted_receive(right, end, sender)
            fd = os.open("/dev/null", os.O_RDONLY)
            try:
                count = len(os.listdir("/proc/self/fd"))
                left.sendmsg([frame], [(socket.SOL_SOCKET, socket.SCM_RIGHTS,
                                       struct.pack("=i", fd))])
                with self.assertRaises(fl.FirstLightRefusal):
                    fl._hosted_receive(right, end, sender)
                self.assertEqual(len(os.listdir("/proc/self/fd")), count)
            finally:
                os.close(fd)

    def test_hosted_one_use_exact_post_wire_and_real_local_reservation(self):
        # Fixture substitutes ONLY the trusted root issuer identity. Real
        # kernel socket credentials, B3 reservation and owner hooks are
        # exercised. No Ollama, network POST, generated response or grant
        # from an actual approved supervisor is claimed.
        for valid in (True, False):
            with self.subTest(valid=valid):
                child, supervisor = socket.socketpair(socket.AF_UNIX, socket.SOCK_SEQPACKET)
                with child, supervisor:
                    for endpoint in (child, supervisor):
                        endpoint.setsockopt(socket.SOL_SOCKET, socket.SO_PASSCRED, 1)
                    actual_sender = (os.getpid(), os.getuid(), os.getgid())
                    end = fl.time.monotonic_ns() + 30_000_000_000
                    original = bytes.fromhex("a"*32)
                    prepared = fl.prepare_chat_request(model=fl.MODEL,
                        messages=[{"role":"user", "content":fl.PROMPT}],
                        endpoint=fl.ENDPOINT, num_ctx=fl.NUM_CTX, max_predict=fl.MAX_PREDICT)
                    digest = bytes.fromhex(prepared.body_sha256)
                    admission = object.__new__(fl.HostedOriginalAdmission)
                    admission._control = child
                    admission._sender = actual_sender
                    admission._thread = threading.current_thread()
                    admission._token = original
                    admission._deadline = end
                    admission._state = "FRESH"
                    admission._digest = None
                    supervisor.send(fl._HOSTED_FRAME.pack(fl._HOSTED_ARM, original,
                        digest, end, b"\0"*16, b"\0"*16))
                    host = fl.RealLocalTrialHost(endpoint=fl.ENDPOINT,
                        owner_lifetime_deadline_ns=end, hosted_admission=admission)
                    frames_seen = []
                    failures = []
                    approvals = []
                    def answer():
                        try:
                            raw = fl._hosted_receive(supervisor, end, actual_sender)
                            marker, token, body, deadline, op, attempt = fl._HOSTED_FRAME.unpack(raw)
                            frames_seen.append((marker, token, body, deadline, op, attempt))
                            supervisor.send(fl._HOSTED_FRAME.pack(fl._HOSTED_GRANT,
                                token, body if valid else b"!"*32, deadline, op, attempt))
                        except BaseException as exc:
                            failures.append(exc)
                    def no_post(**kw):
                        kw["before_post"](kw["expected_request"])
                        approvals.append(True)
                        raise fl.ChatRefusal("FIXTURE_NO_NETWORK_POST")
                    try:
                        with patch.object(fl.os, "getppid", return_value=actual_sender[0]):
                            host.stage_submission(fl.MODEL, fl.PROMPT)
                            operation = host.submit(fl.PROMPT)
                            thread = threading.Thread(target=answer)
                            thread.start()
                            try:
                                with patch.object(fl, "stream_chat", side_effect=no_post):
                                    frames = list(host.run_internal())
                                self.assertEqual(frames[-1].payload["event"], "UNKNOWN_HOLD")
                            finally:
                                thread.join(timeout=5)
                            self.assertFalse(thread.is_alive())
                            self.assertEqual(failures, [])
                            self.assertEqual(len(frames_seen), 1)
                            self.assertEqual(frames_seen[0][:4],
                                (fl._HOSTED_POST, original, digest, end))
                            self.assertEqual(frames_seen[0][4],
                                bytes.fromhex(operation.operation_id[len("first-light-"):]))
                            self.assertEqual(frames_seen[0][5],
                                bytes.fromhex(host._attempt[len("a_"):]))
                            self.assertEqual(approvals, [True] if valid else [])
                            self.assertTrue(host._post_spent)
                            self.assertEqual(admission._state, "SPENT")
                            self.assertEqual(child.fileno(), -1)
                            with self.assertRaises(fl.FirstLightRefusal):
                                host._before_original_post(prepared)
                    finally:
                        host.close()

    def test_local_original_wire_separates_hosted_and_local_grants(self):
        profile = fl.CHERRY_DESKTOP_PROFILE
        prepared = fl.prepare_chat_request(model=profile.model,
            messages=[{"role":"user", "content":fl.PROMPT}], endpoint=fl.ENDPOINT,
            num_ctx=profile.num_ctx,max_predict=profile.max_predict)
        digest = bytes.fromhex(prepared.body_sha256)
        for marker in (fl._LOCAL_GRANT, fl._HOSTED_GRANT):
            with self.subTest(marker=marker):
                child, supervisor = socket.socketpair(socket.AF_UNIX, socket.SOCK_SEQPACKET)
                with child, supervisor:
                    for sock in (child, supervisor):
                        sock.setsockopt(socket.SOL_SOCKET,socket.SO_PASSCRED,1)
                    sender = (os.getpid(),os.getuid(),os.getgid())
                    deadline = fl.time.monotonic_ns()+30_000_000_000
                    token = bytes.fromhex("c"*32)
                    admission = object.__new__(fl.LocalOriginalAdmission)
                    admission._control, admission._sender = child,sender
                    admission._thread = threading.current_thread()
                    admission._token, admission._deadline = token,deadline
                    admission._state, admission._digest = "FRESH",None
                    supervisor.send(fl._HOSTED_FRAME.pack(fl._LOCAL_ARM,token,digest,
                        deadline,b"\0"*16,b"\0"*16))
                    with self.assertRaisesRegex(fl.FirstLightRefusal,"HOSTED_ADMISSION_CHANNEL_REFUSED"):
                        fl.RealLocalTrialHost(hosted_admission=admission,profile=profile)
                    with self.assertRaisesRegex(fl.FirstLightRefusal,"HOSTED_ADMISSION_CHANNEL_REFUSED"):
                        fl.RealLocalTrialHost(local_admission=admission)
                    host = fl.RealLocalTrialHost(endpoint=fl.ENDPOINT,profile=profile,
                        owner_lifetime_deadline_ns=deadline,local_admission=admission)
                    seen, failures, authorized = [], [], []
                    def answer():
                        try:
                            frame = fl._HOSTED_FRAME.unpack(
                                fl._hosted_receive(supervisor,deadline,sender))
                            seen.append(frame)
                            supervisor.send(fl._HOSTED_FRAME.pack(marker,*frame[1:]))
                        except BaseException as exc:
                            failures.append(exc)
                    def no_post(**kw):
                        kw["before_post"](kw["expected_request"])
                        authorized.append(True)
                        raise fl.ChatRefusal("FIXTURE_NO_NETWORK_POST")
                    try:
                        with patch.object(fl.os,"getppid",return_value=sender[0]):
                            host.stage_submission(profile.model,fl.PROMPT)
                            host.submit(fl.PROMPT)
                            t = threading.Thread(target=answer)
                            t.start()
                            try:
                                with patch.object(fl,"stream_chat",side_effect=no_post):
                                    self.assertEqual(list(host.run_internal())[-1].payload["event"],
                                                     "UNKNOWN_HOLD")
                            finally:
                                t.join(timeout=5)
                            self.assertFalse(t.is_alive())
                            self.assertEqual(failures,[])
                            self.assertEqual(seen[0][:4],(fl._LOCAL_POST,token,digest,deadline))
                            self.assertEqual(authorized,[True] if marker==fl._LOCAL_GRANT else [])
                            self.assertEqual(admission._state,"SPENT")
                            self.assertTrue(host._post_spent)
                    finally:
                        host.close()

    def test_session_owner_retains_canonical_journal_until_explicit_close(self):
        peer, transport = self.peer([packet("READY", done=True)])
        host = fl.FirstLightTrialHost(test_transport=transport)
        self.addCleanup(lambda: None if host._closed else host.close())
        self.assertIsNone(host._session)
        op = host.submit(fl.PROMPT)
        session = host._session
        db = session.db
        self.assertIs(host._db, db)
        self.assertEqual(op.context_ref.session_id, session.session_id)
        self.assertEqual(list(host.run_internal())[-1].payload["event"], "COMMITTED")
        self.assertIs(host._session, session)
        self.assertIs(session.journal.db, db)
        self.assertEqual(db.execute(
            "SELECT role,body FROM forest_turns ORDER BY ordinal").fetchall(),
            [("user", fl.PROMPT), ("assistant", "READY")])
        self.assertEqual(host.local_outcome(), "COMMITTED_LOCAL")
        # This extraction must not rearm the single-input trial.
        with self.assertRaisesRegex(fl.FirstLightRefusal, "TRIAL_ALREADY_USED"):
            session.begin(fl.PROMPT)
        self.assertEqual(host.close(), "COMMITTED_LOCAL")
        self.assertIsNone(host._session)
        self.assertIsNone(host._db)
        with self.assertRaises(sqlite3.ProgrammingError):
            db.execute("SELECT 1")
        self.assertEqual(len(peer.observed), 1)

    def test_first_light_committed_history_survives_owner_disposal(self):
        peer, transport = self.peer([packet("READY", done=True)])
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "fixture.sqlite"
            host = fl.FirstLightTrialHost(test_transport=transport,
                                          test_journal=sqlite3.connect(path))
            try:
                first = host.submit(fl.PROMPT)
                list(host.run_internal())
                second = host.submit_next(fl.FOLLOWUP_PROMPTS[0])
                list(host.run_internal())
                receipt = host.local_commit_reference()
                self.assertEqual(receipt.committed_revision, 4)
                self.assertEqual(first.context_ref.session_id,
                                 second.context_ref.session_id)
            finally:
                host.close()
            db = sqlite3.connect(path.as_uri() + "?mode=ro", uri=True)
            try:
                db.execute("PRAGMA query_only=ON")
                inspector = ForestOutboxExpectationInspector(ForestSessionJournal(db))
                result = inspector.inspect(owner=fl.OWNER,
                    session_id=second.context_ref.session_id,
                    attempt_id=receipt.attempt_id)
                self.assertEqual(result["forestWriteState"], "FOREST_COMMITTED")
                self.assertEqual(result["recoveryClassification"], "EXPECTED_EVENT_OBSERVED_LOCAL_ONLY")
                self.assertEqual(result["localTerminalEvent"], "LOCAL_COMMITTED")
                self.assertEqual(result["c5Settlement"], "UNKNOWN_HOLD")
                self.assertFalse(result["safeToRetryInference"])
                self.assertFalse(result["safeToReleaseRevocation"])
                self.assertEqual(db.execute(
                    "SELECT role,body FROM forest_turns ORDER BY ordinal").fetchall(),
                    [("user", fl.PROMPT), ("assistant", "READY"),
                     ("user", fl.FOLLOWUP_PROMPTS[0]), ("assistant", "READY")])
            finally:
                db.close()
            self.assertEqual(len(peer.observed), 2)

    def test_first_light_abrupt_worker_loss_preserves_reserved_local_attempt(self):
        # Real process exit skips generator finally/host.close. No provider
        # is invoked. Parent reads the existing journal, never resumes it.
        script = """
import json, os, sqlite3, sys
sys.path.insert(0, sys.argv[1])
import first_light_trial_host as fl
def forbidden(**kw):
    raise AssertionError("provider must not run")
host = fl.FirstLightTrialHost(test_transport=forbidden,
                             test_journal=sqlite3.connect(sys.argv[2]))
op = host.submit(fl.PROMPT)
stream = host.run_internal()
assert next(stream).payload["event"] == "REQUESTED"
reserved = next(stream)
assert reserved.payload["event"] == "RESERVED"
print(json.dumps([op.context_ref.session_id, reserved.attempt_id]), flush=True)
os._exit(0)
"""
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "fixture.sqlite"
            completed = subprocess.run(
                [sys.executable, "-I", "-B", "-c", script,
                 str(Path(fl.__file__).resolve().parent), str(path)],
                cwd=tmp, env={"HOME": tmp, "TMPDIR": tmp, "LANG": "C.UTF-8"},
                capture_output=True, text=True, timeout=10, check=True)
            self.assertEqual(completed.stderr, "")
            session, attempt = json.loads(completed.stdout)
            db = sqlite3.connect(path.as_uri() + "?mode=ro", uri=True)
            try:
                db.execute("PRAGMA query_only=ON")
                result = ForestOutboxExpectationInspector(ForestSessionJournal(db)).inspect(
                    owner=fl.OWNER, session_id=session, attempt_id=attempt)
                self.assertEqual(result["forestWriteState"], "FOREST_RESERVED")
                self.assertEqual(result["recoveryClassification"], "EXPECTED_EVENT_PENDING_HOLD")
                self.assertIsNone(result["localEventId"])
                self.assertEqual(result["c5Settlement"], "UNKNOWN_HOLD")
                self.assertFalse(result["safeToRetryInference"])
                self.assertFalse(result["safeToReleaseRevocation"])
                self.assertEqual(db.execute(
                    "SELECT role,body FROM forest_turns").fetchall(), [("user", fl.PROMPT)])
            finally:
                db.close()
            # The fixture injection is initialization only, never reopen
            # for execution; the existing schema must refuse bootstrap.
            replacement = fl.FirstLightTrialHost(test_transport=lambda **kw: iter(()),
                                                test_journal=sqlite3.connect(path))
            with self.assertRaisesRegex(fl.FirstLightRefusal, "TRIAL_SETUP_HOLD"):
                replacement.submit(fl.PROMPT)
            self.assertEqual(replacement.close(), "UNKNOWN_HOLD")
            db = sqlite3.connect(path.as_uri() + "?mode=ro", uri=True)
            try:
                self.assertEqual(db.execute(
                    "SELECT status FROM forest_attempts_b3").fetchall(), [("RESERVED",)])
            finally:
                db.close()

    def test_first_light_lost_worker_after_http_effect_or_local_commit(self):
        # The peer is the existing disposable HTTP fixture, NOT Ollama.
        # Retain only original reservation identity in the parent; never
        # consume a terminal receipt from the child that abruptly exits.
        script = """
import json, os, sqlite3, sys
sys.path.insert(0, sys.argv[1])
import first_light_trial_host as fl
from ollama_chat_transport import stream_chat
def transport(**kw):
    kw["endpoint"] = sys.argv[3]
    yield from stream_chat(**kw)
host = fl.FirstLightTrialHost(test_transport=transport,
                             test_journal=sqlite3.connect(sys.argv[2]))
op = host.submit(fl.PROMPT)
prior = None
if sys.argv[5] == "second":
    list(host.run_internal())
    prior = host.local_commit_reference().attempt_id
    op = host.submit_next(fl.FOLLOWUP_PROMPTS[0])
stream = host.run_internal()
assert next(stream).payload["event"] == "REQUESTED"
reserved = next(stream)
assert reserved.payload["event"] == "RESERVED"
print(json.dumps([op.context_ref.session_id, reserved.attempt_id, prior]), flush=True)
for frame in stream:
    if frame.payload["event"] == sys.argv[4]:
        os._exit(73 if sys.argv[4] == "DELTA" else 74)
raise AssertionError("original exit boundary not reached")
"""
        for boundary, code, local, revision, turn in (
                ("DELTA", 73, "FOREST_RESERVED", 1, "first"),
                ("COMMITTED", 74, "FOREST_COMMITTED", 2, "first"),
                ("DELTA", 73, "FOREST_RESERVED", 3, "second"),
                ("COMMITTED", 74, "FOREST_COMMITTED", 4, "second")):
            with self.subTest(boundary=boundary, turn=turn), tempfile.TemporaryDirectory() as tmp:
                peer, _ = self.peer([packet("RE"), packet("ADY", done=True)])
                path = Path(tmp) / "fixture.sqlite"
                completed = subprocess.run(
                    [sys.executable, "-I", "-B", "-c", script,
                     str(Path(fl.__file__).resolve().parent), str(path),
                     peer.fixture_endpoint, boundary, turn],
                    cwd=tmp, env={"HOME": tmp, "TMPDIR": tmp, "LANG": "C.UTF-8"},
                    capture_output=True, text=True, timeout=10)
                self.assertEqual(completed.returncode, code, completed.stderr)
                self.assertEqual(completed.stderr, "")
                session, attempt, prior = json.loads(completed.stdout)
                count = 2 if turn == "second" else 1
                self.assertEqual(len(peer.observed), count)
                self.assertEqual(peer.observed[0], ("POST", "/api/chat", {
                    "model": fl.MODEL,
                    "messages": [{"role": "user", "content": fl.PROMPT}],
                    "stream": True, "options": {"num_predict": 32, "num_ctx": 2048}}))
                self.assertEqual(len(peer.observed_bytes), count)
                self.assertEqual(hashlib.sha256(peer.observed_bytes[0]).hexdigest(),
                                 "e4faea266b440742199c9e97803de2a19d656f1c9a7dd18ab733f2eaf7ca75af")
                if turn == "second":
                    self.assertIsNotNone(prior)
                    self.assertNotEqual(prior, attempt)
                    self.assertEqual(peer.observed[1], ("POST", "/api/chat", {
                        "model": fl.MODEL,
                        "messages": [{"role": "user", "content": fl.PROMPT},
                                     {"role": "assistant", "content": "READY"},
                                     {"role": "user", "content": fl.FOLLOWUP_PROMPTS[0]}],
                        "stream": True, "options": {"num_predict": 32, "num_ctx": 2048}}))
                else:
                    self.assertIsNone(prior)
                db = sqlite3.connect(path.as_uri() + "?mode=ro", uri=True)
                try:
                    db.execute("PRAGMA query_only=ON")
                    result = ForestOutboxExpectationInspector(ForestSessionJournal(db)).inspect(
                        owner=fl.OWNER, session_id=session, attempt_id=attempt)
                    self.assertEqual(result["forestWriteState"], local)
                    self.assertEqual(result["recoveryClassification"],
                        "EXPECTED_EVENT_OBSERVED_LOCAL_ONLY" if boundary == "COMMITTED"
                        else "EXPECTED_EVENT_PENDING_HOLD")
                    self.assertEqual(result["localTerminalEvent"],
                        "LOCAL_COMMITTED" if boundary == "COMMITTED" else "LOCAL_EVENT_NOT_OBSERVED")
                    self.assertEqual(db.execute("SELECT count(*) FROM forest_local_terminal_events_b4f").fetchone(),
                        ((1 if prior else 0) + (1 if boundary == "COMMITTED" else 0),))
                    self.assertEqual(result["c5Settlement"], "UNKNOWN_HOLD")
                    self.assertFalse(result["terminalReceiptAuthenticated"])
                    self.assertFalse(result["safeToRetryInference"])
                    self.assertFalse(result["safeToReleaseRevocation"])
                    self.assertEqual(db.execute(
                        "SELECT revision FROM forest_sessions").fetchone(), (revision,))
                    expected = [("user", fl.PROMPT)]
                    if prior is not None:
                        earlier = ForestOutboxExpectationInspector(ForestSessionJournal(db)).inspect(
                            owner=fl.OWNER, session_id=session, attempt_id=prior)
                        self.assertEqual(earlier["forestWriteState"], "FOREST_COMMITTED")
                        self.assertEqual(earlier["recoveryClassification"], "EXPECTED_EVENT_OBSERVED_LOCAL_ONLY")
                        self.assertEqual(earlier["localTerminalEvent"], "LOCAL_COMMITTED")
                        self.assertFalse(earlier["terminalReceiptAuthenticated"])
                        self.assertFalse(earlier["safeToRetryInference"])
                        self.assertFalse(earlier["safeToReleaseRevocation"])
                        expected.extend([("assistant", "READY"),
                                         ("user", fl.FOLLOWUP_PROMPTS[0])])
                    self.assertEqual(db.execute(
                        "SELECT status FROM forest_attempts_b3 ORDER BY expected_revision"
                    ).fetchall(), ([("COMMITTED",)] if prior else []) +
                        [("COMMITTED" if boundary == "COMMITTED" else "RESERVED",)])
                    if boundary == "COMMITTED":
                        expected.append(("assistant", "READY"))
                    self.assertEqual(db.execute(
                        "SELECT role,body FROM forest_turns ORDER BY ordinal").fetchall(),
                        expected)
                finally:
                    db.close()
                self.assertEqual(len(peer.observed), count)

    def test_file_fixture_missing_terminal_event_fences_successor(self):
        peer, transport = self.peer([packet("READY", done=True)])
        with tempfile.TemporaryDirectory() as tmp:
            host = fl.FirstLightTrialHost(test_transport=transport,
                test_journal=sqlite3.connect(Path(tmp) / "fixture.sqlite"))
            try:
                host.submit(fl.PROMPT)
                list(host.run_internal())
                self.assertIsNotNone(host.local_commit_reference())
                # Simulate a privileged local edit; triggers are not custody.
                host._db.execute("DROP TRIGGER forest_b4f_deny_delete")
                host._db.execute("DELETE FROM forest_local_terminal_events_b4f")
                host._db.commit()
                self.assertIsNone(host.local_commit_reference())
                self.assertEqual(host.local_outcome(), "UNKNOWN_HOLD")
                with self.assertRaisesRegex(fl.FirstLightRefusal, "CONTINUATION_HOLD"):
                    host.submit_next(fl.FOLLOWUP_PROMPTS[0])
                self.assertEqual(host._db.execute("SELECT revision FROM forest_sessions").fetchone(), (2,))
                self.assertEqual(len(peer.observed), 1)
            finally:
                host.close()

    def test_session_owner_rejects_foreign_thread_mutation(self):
        host = fl.FirstLightTrialHost(test_transport=lambda **kw: iter(()))
        self.addCleanup(lambda: None if host._closed else host.close())
        host.submit(fl.PROMPT)
        session = host._session
        refused = []

        def foreign():
            for action in (session.tick, lambda: session.begin(fl.PROMPT),
                           session.close):
                try:
                    action()
                except fl.FirstLightRefusal as exc:
                    refused.append(str(exc))

        thread = threading.Thread(target=foreign)
        thread.start()
        thread.join(timeout=2)
        self.assertFalse(thread.is_alive())
        self.assertEqual(refused, ["OWNER_ACTION_UNAVAILABLE"] * 3)
        self.assertEqual(host._db.execute(
            "SELECT revision FROM forest_sessions").fetchone(), (1,))
        self.assertEqual(host.close(), "UNKNOWN_HOLD")

    def test_three_public_operations_share_canonical_session_and_context(self):
        peer, transport = self.peer([packet("READY", done=True)])
        host = fl.FirstLightTrialHost(test_transport=transport)
        self.addCleanup(lambda: None if host._closed else host.close())
        op = host.submit(fl.PROMPT)
        session = host._session
        expected = []
        operations = []
        attempts = []
        for index, prompt in enumerate((fl.PROMPT,) + fl.FOLLOWUP_PROMPTS):
            if index:
                op = host.submit_next(prompt)
                with self.assertRaisesRegex(RuntimeEventRefusal, "OPERATION_MISMATCH"):
                    host.request_stop(operations[-1], attempts[-1])
            operations.append(op)
            self.assertIs(host._session, session)
            self.assertEqual(op.context_ref.session_id, session.session_id)
            self.assertEqual(op.context_ref.expected_revision, index * 2 + 1)
            expected.append({"role": "user", "content": prompt})
            gen = host.run_internal()
            with self.assertRaisesRegex(fl.FirstLightRefusal, "PREDECESSOR_UNSETTLED"):
                host.submit_next(fl.FOLLOWUP_PROMPTS[0])
            frames = list(gen)
            self.assertEqual(frames[-1].payload["event"], "COMMITTED")
            self.assertTrue(all(f.operation == op for f in frames))
            attempts.append(frames[-1].attempt_id)
            self.assertEqual(host.local_outcome(), "COMMITTED_LOCAL")
            self.assertEqual(peer.observed[-1][2]["messages"], expected)
            expected.append({"role": "assistant", "content": "READY"})
            committed = host.local_commit_reference()
            self.assertIs(committed.operation, op)
            self.assertEqual(committed.attempt_id, attempts[-1])
            self.assertEqual(committed.committed_revision, (index + 1) * 2)
            self.assertEqual(committed.history_digest, hashlib.sha256(
                json.dumps(expected, ensure_ascii=True, separators=(",", ":")).encode("ascii")
            ).hexdigest())
            self.assertEqual(committed.reply_turn_id, session.db.execute(
                "SELECT turn_id FROM forest_turns WHERE ordinal=?",
                ((index + 1) * 2,)).fetchone()[0])
            self.assertFalse(hasattr(committed, "nextTurnAllowed"))
        self.assertEqual(len({o.operation_id for o in operations}), 3)
        self.assertEqual(len(set(attempts)), 3)
        self.assertEqual(session.db.execute(
            "SELECT revision FROM forest_sessions").fetchone(), (6,))
        self.assertEqual(session.db.execute(
            "SELECT status FROM forest_attempts_b3 ORDER BY expected_revision").fetchall(),
            [("COMMITTED",)] * 3)
        self.assertEqual(session.db.execute(
            "SELECT role,body FROM forest_turns ORDER BY ordinal").fetchall(),
            [(m["role"], m["content"]) for m in expected])
        with self.assertRaisesRegex(fl.FirstLightRefusal, "CONTINUATION_REFUSED"):
            host.submit_next(fl.FOLLOWUP_PROMPTS[0])
        self.assertEqual(host.close(), "COMMITTED_LOCAL")
        self.assertEqual(len(peer.observed), 3)

    def test_successor_preparation_pins_exact_bytes_before_append(self):
        peer, transport = self.peer([packet("READY", done=True)])
        host = fl.FirstLightTrialHost(test_transport=transport)
        self.addCleanup(lambda: None if host._closed else host.close())
        first = host.submit(fl.PROMPT)
        list(host.run_internal())
        original = host.local_commit_reference()
        plan = host._successor_plan(fl.FOLLOWUP_PROMPTS[0])
        self.assertEqual(plan.predecessor, original)
        self.assertIs(plan.predecessor.operation, first)
        self.assertEqual(host._db.execute(
            "SELECT revision FROM forest_sessions").fetchone(), (2,))
        self.assertEqual(len(peer.observed), 1)
        self.assertEqual(host.phase, "LOCAL_COMMITTED")
        successor = host.submit_next(fl.FOLLOWUP_PROMPTS[0])
        self.assertEqual(host._successor_request, plan.request)
        self.assertEqual(successor.context_ref.session_id, first.context_ref.session_id)
        list(host.run_internal())
        self.assertEqual(len(peer.observed), 2)
        self.assertEqual(peer.observed_bytes[-1], plan.request.body)
        self.assertEqual(host.local_commit_reference().committed_revision, 4)

    def test_successor_serialization_failure_precedes_append(self):
        peer, transport = self.peer([packet("READY", done=True)])
        host = fl.FirstLightTrialHost(test_transport=transport)
        self.addCleanup(lambda: None if host._closed else host.close())
        host.submit(fl.PROMPT)
        list(host.run_internal())
        with patch.object(fl, "prepare_chat_request",
                          side_effect=fl.ChatRefusal("REFUSED")):
            with self.assertRaisesRegex(fl.FirstLightRefusal, "CONTINUATION_HOLD"):
                host.submit_next(fl.FOLLOWUP_PROMPTS[0])
        self.assertEqual(host._db.execute(
            "SELECT revision FROM forest_sessions").fetchone(), (2,))
        self.assertEqual(host.phase, "UNKNOWN_HOLD")
        self.assertEqual(len(peer.observed), 1)

    def test_continuation_fences_changed_history(self):
        peer, transport = self.peer([packet("READY", done=True)])
        host = fl.FirstLightTrialHost(test_transport=transport)
        self.addCleanup(lambda: None if host._closed else host.close())
        op = host.submit(fl.PROMPT)
        list(host.run_internal())
        host._db.execute("UPDATE forest_turns SET body=? WHERE turn_id=?",
                         ("changed", op.context_ref.user_turn_id))
        host._db.commit()
        self.assertIsNone(host.local_commit_reference())
        self.assertEqual(host.local_outcome(), "UNKNOWN_HOLD")
        with self.assertRaisesRegex(fl.FirstLightRefusal, "CONTINUATION_HOLD"):
            host.submit_next(fl.FOLLOWUP_PROMPTS[0])
        self.assertEqual(host.phase, "UNKNOWN_HOLD")
        self.assertEqual(host._db.execute(
            "SELECT count(*) FROM forest_turns").fetchone(), (2,))
        with self.assertRaisesRegex(fl.FirstLightRefusal, "PREDECESSOR_UNSETTLED"):
            host.submit_next(fl.FOLLOWUP_PROMPTS[0])
        self.assertEqual(len(peer.observed), 1)

    def test_continuation_refused_after_aborted_original_and_on_native_host(self):
        peer, transport = self.peer([packet("partial"), packet(" more", done=True)])
        host = fl.FirstLightTrialHost(test_transport=transport)
        op = host.submit(fl.PROMPT)
        gen = host.run_internal()
        try:
            for _ in range(4):
                frame = next(gen)
            self.assertEqual(host.request_stop(op, frame.attempt_id), "STOP_LATCHED")
            self.assertEqual(list(gen)[-1].payload["event"], "UNKNOWN_HOLD")
            self.assertEqual(host.local_outcome(), "ABORTED_LOCAL")
            with self.assertRaisesRegex(fl.FirstLightRefusal, "PREDECESSOR_UNSETTLED"):
                host.submit_next(fl.FOLLOWUP_PROMPTS[0])
            self.assertEqual(host._db.execute(
                "SELECT count(*) FROM forest_turns").fetchone(), (1,))
        finally:
            gen.close()
            host.close()
        self.assertEqual(len(peer.observed), 1)
        native = fl.RealLocalTrialHost()
        self.assertFalse(hasattr(native, "submit_next"))
        with self.assertRaisesRegex(fl.FirstLightRefusal, "PREDECESSOR_UNSETTLED"):
            native.stage_successor(fl.MODEL, fl.FOLLOWUP_PROMPTS[0])
        self.assertIsNone(native._db)
        self.assertFalse(native._post_spent)
        self.assertIsNone(native._prepared)
        self.assertEqual(native.close(), "UNKNOWN_HOLD")

    def test_local_commit_reference_requires_retired_original_and_current_history(self):
        peer, transport = self.peer([packet("READY", done=True)])
        host = fl.FirstLightTrialHost(test_transport=transport)
        self.addCleanup(lambda: None if host._closed else host.close())
        first = host.submit(fl.PROMPT)
        self.assertIsNone(host.local_commit_reference())
        gen = host.run_internal()
        try:
            while next(gen).payload["event"] != "COMMITTED":
                pass
            with self.assertRaisesRegex(fl.FirstLightRefusal, "ORIGINAL_ACTIVE"):
                host.local_commit_reference()
        finally:
            gen.close()
        receipt = host.local_commit_reference()
        self.assertIs(receipt.operation, first)
        with self.assertRaises(AttributeError):
            receipt.committed_revision = 7
        successor = host.submit_next(fl.FOLLOWUP_PROMPTS[0])
        self.assertIsNone(host.local_commit_reference())
        self.assertIsNot(receipt.operation, successor)
        list(host.run_internal())
        next_receipt = host.local_commit_reference()
        self.assertEqual(next_receipt.committed_revision, 4)
        self.assertNotEqual(next_receipt.history_digest, receipt.history_digest)
        host._db.execute("UPDATE forest_turns SET body=? WHERE turn_id=?",
                         ("changed", receipt.reply_turn_id))
        host._db.commit()
        self.assertIsNone(host.local_commit_reference())
        self.assertEqual(host.close(), "UNKNOWN_HOLD")
        self.assertEqual(len(peer.observed), 2)

    def test_real_owner_requires_explicit_endpoint_and_no_test_transport(self):
        host = fl.RealLocalTrialHost()
        with self.assertRaisesRegex(fl.FirstLightRefusal, "^NATIVE_ADMISSION_HOLD$"):
            host.stage_submission(fl.MODEL, fl.PROMPT)
        self.assertEqual(host.close(), "UNKNOWN_HOLD")
        with self.assertRaises(TypeError):
            fl.RealLocalTrialHost(test_transport=lambda **kw: iter(()))
        with self.assertRaises(TypeError):
            fl.RealLocalTrialHost(test_journal="fixture.sqlite")
        with self.assertRaisesRegex(fl.FirstLightRefusal, "TEST_JOURNAL_INVALID"):
            fl.FirstLightTrialHost(test_transport=lambda **kw: iter(()),
                                   test_journal="fixture.sqlite")

    def test_fixed_public_exact_request_and_one_original_commit(self):
        peer, transport = self.peer([packet("RE"), packet("ADY", done=True)])
        host = fl.FirstLightTrialHost(test_transport=transport)
        self.addCleanup(lambda: None if host._closed else host.close())
        with self.assertRaisesRegex(fl.FirstLightRefusal, "PUBLIC_INPUT_MISMATCH"):
            host.submit("other text")
        self.assertEqual(peer.observed, [])
        op = host.submit(fl.PROMPT)
        self.assertEqual(host.phase, "PREPARED")
        self.assertEqual(peer.observed, [])
        with self.assertRaisesRegex(fl.FirstLightRefusal, "TRIAL_ALREADY_USED"):
            host.submit(fl.PROMPT)
        frames = list(host.run_internal())
        self.assertEqual([f.payload["event"] for f in frames],
                         ["REQUESTED", "RESERVED", "STARTED", "DELTA",
                          "DELTA", "COMMITTED"])
        self.assertTrue(all(f.operation == op for f in frames))
        self.assertEqual(frames[-1].payload["text"], "READY")
        self.assertEqual(peer.observed, [("POST", "/api/chat", {
            "model": fl.MODEL, "messages": [{"role": "user", "content": fl.PROMPT}],
            "stream": True, "options": {"num_predict": 32, "num_ctx": 2048}})])
        self.assertEqual(host.local_outcome(), "COMMITTED_LOCAL")
        self.assertEqual(host.phase, "LOCAL_COMMITTED")
        with self.assertRaisesRegex(fl.FirstLightRefusal, "TRIAL_ALREADY_USED"):
            list(host.run_internal())
        self.assertEqual(host.close(), "COMMITTED_LOCAL")
        self.assertEqual(len(peer.observed), 1)

    def test_original_stop_and_local_abort_are_not_provider_settlement(self):
        peer, transport = self.peer([packet("partial"), packet(" more", done=True)])
        host = fl.FirstLightTrialHost(test_transport=transport)
        op = host.submit(fl.PROMPT)
        gen = host.run_internal()
        try:
            for event in ("REQUESTED", "RESERVED", "STARTED", "DELTA"):
                frame = next(gen)
                self.assertEqual(frame.payload["event"], event)
            with self.assertRaisesRegex(RuntimeEventRefusal, "OPERATION_MISMATCH"):
                host.request_stop(replace(op, operation_id="other"), frame.attempt_id)
            self.assertEqual(host.request_stop(op, frame.attempt_id), "STOP_LATCHED")
            with self.assertRaisesRegex(fl.FirstLightRefusal, "ORIGINAL_ACTIVE"):
                host.close()
            self.assertEqual(list(gen)[-1].payload["event"], "UNKNOWN_HOLD")
            self.assertEqual(host.phase, "UNKNOWN_HOLD")
            self.assertEqual(host.local_outcome(), "ABORTED_LOCAL")
            with self.assertRaisesRegex(fl.FirstLightRefusal, "TRIAL_ALREADY_USED"):
                list(host.run_internal())
            self.assertEqual(len(peer.observed), 1)
        finally:
            gen.close()
            self.assertEqual(host.close(), "ABORTED_LOCAL")
        self.assertEqual(host.phase, "UNKNOWN_HOLD")

    def test_extra_turn_refused_before_body_read_or_transport(self):
        calls = []
        host = fl.FirstLightTrialHost(test_transport=lambda **kw: calls.append(kw))
        op = host.submit(fl.PROMPT)
        host._db.execute(
            "INSERT INTO forest_turns VALUES (?,?,?,?,?,?,?,?)",
            ("extra", op.context_ref.session_id, 2, "user", "", "", "extra", 3))
        host._db.commit()
        reads = []

        def authorizer(action, table, column, *_):
            if action == sqlite3.SQLITE_READ and table == "forest_turns" and column == "body":
                reads.append(column)
                return sqlite3.SQLITE_DENY
            return sqlite3.SQLITE_OK
        host._db.set_authorizer(authorizer)
        try:
            self.assertEqual(list(host.run_internal())[-1].payload["event"], "UNKNOWN_HOLD")
            self.assertEqual(reads, [])
            self.assertEqual(calls, [])
            self.assertEqual(host.local_outcome(), "UNKNOWN_HOLD")
        finally:
            host._db.set_authorizer(None)
            host.close()

    def test_changed_prompt_same_metadata_refused_before_transport(self):
        calls = []
        host = fl.FirstLightTrialHost(test_transport=lambda **kw: calls.append(kw))
        op = host.submit(fl.PROMPT)
        host._db.execute("UPDATE forest_turns SET body=? WHERE turn_id=?",
                         ("changed", op.context_ref.user_turn_id))
        host._db.commit()
        try:
            frames = list(host.run_internal())
            self.assertEqual([f.payload["event"] for f in frames],
                             ["REQUESTED", "UNKNOWN_HOLD"])
            self.assertEqual(calls, [])
            self.assertEqual(host.local_outcome(), "UNKNOWN_HOLD")
            self.assertEqual(host._db.execute(
                "SELECT count(*) FROM forest_attempts_b3").fetchone(), (0,))
        finally:
            host.close()

    def test_changed_original_reservation_refused_before_transport(self):
        peer, transport = self.peer([packet("READY", done=True)])
        host = fl.FirstLightTrialHost(test_transport=transport)
        self.addCleanup(lambda: None if host._closed else host.close())
        host.submit(fl.PROMPT)
        gen = host.run_internal()
        try:
            self.assertEqual(next(gen).payload["event"], "REQUESTED")
            reserved = next(gen)
            self.assertEqual(reserved.payload["event"], "RESERVED")
            host._db.execute(
                "UPDATE forest_attempts_b3 SET status='ABORTED' WHERE attempt_id=?",
                (reserved.attempt_id,))
            host._db.commit()
            self.assertEqual(list(gen)[-1].payload["event"], "UNKNOWN_HOLD")
            self.assertEqual(peer.observed, [])
            self.assertEqual(host.phase, "UNKNOWN_HOLD")
        finally:
            gen.close()

    def test_native_wire_profile_preserves_boundary_and_closes_original(self):
        events = [{"event": "DELTA", "text": "é" * 4}
                  for _ in range(fl.NATIVE_MAX_DELTAS)]
        complete = {"event": "COMPLETE", "text": "é" * 256}
        closed = []
        def original():
            try:
                yield from events
                yield complete
            finally:
                closed.append(True)
        self.assertEqual(list(fl._bounded_native_reply(original())),
                         events + [complete])
        self.assertEqual(closed, [True])

    def test_native_wire_profile_refuses_without_completion_or_truncation(self):
        for deltas in (
                ["x"] * (fl.NATIVE_MAX_DELTAS + 1),
                ["é" * 257], ["x" + chr(0)], [""], [chr(0xD800)]):
            closed, observed = [], []
            def original():
                try:
                    for text in deltas:
                        yield {"event": "DELTA", "text": text}
                    yield {"event": "COMPLETE", "text": "".join(deltas)}
                finally:
                    closed.append(True)
            with self.subTest(count=len(deltas), first=ascii(deltas[0])[:40]), self.assertRaisesRegex(
                    fl.FirstLightRefusal, "NATIVE_REPLY_WIRE_LIMIT"):
                observed.extend(fl._bounded_native_reply(original()))
            self.assertEqual(closed, [True])
            self.assertNotIn("COMPLETE", [e["event"] for e in observed])
            self.assertLessEqual(len(observed), fl.NATIVE_MAX_DELTAS)
            self.assertLessEqual(sum(len(e["text"].encode("utf-8"))
                                     for e in observed), fl.NATIVE_MAX_REPLY_BYTES)

    def test_original_transport_deadline_is_absolute_and_not_renewed(self):
        ns = 1_000_000_000
        with patch.object(fl.time, "monotonic_ns", return_value=100*ns) as clock:
            for end, expected in ((280*ns, 220*ns), (150*ns, 140*ns)):
                host = fl.RealLocalTrialHost(owner_lifetime_deadline_ns=end)
                clock.return_value = 100*ns
                host._bind_original_transport_deadline()
                self.assertEqual(host._check_original_transport_deadline(), expected)
                clock.return_value = expected - 1
                self.assertEqual(host._check_original_transport_deadline(), expected)
                with self.assertRaisesRegex(fl.FirstLightRefusal, "ORIGINAL_DEADLINE_ALREADY_BOUND"):
                    host._bind_original_transport_deadline()
                clock.return_value = expected
                with self.assertRaisesRegex(fl.FirstLightRefusal, "ORIGINAL_DEADLINE_UNAVAILABLE"):
                    host._check_original_transport_deadline()
                self.assertIsNone(host._db)
                self.assertFalse(host._post_spent)
                self.assertEqual(host.close(), "UNKNOWN_HOLD")
            for end in (None, True, 110*ns, 109*ns, 2**63):
                clock.return_value = 100*ns
                host = fl.RealLocalTrialHost(owner_lifetime_deadline_ns=end)
                with self.assertRaisesRegex(fl.FirstLightRefusal, "OWNER_DEADLINE_UNAVAILABLE"):
                    host._bind_original_transport_deadline()
                self.assertIsNone(host._transport_deadline_ns)
                host.close()

    def test_native_deadline_binding_never_creates_admission(self):
        with patch.object(fl.sqlite3, "connect", side_effect=AssertionError("storage")), \
             patch.object(fl, "stream_chat", side_effect=AssertionError("network")):
            host = fl.RealLocalTrialHost(endpoint="http://127.0.0.1:22114",
                owner_lifetime_deadline_ns=fl.time.monotonic_ns()+180_000_000_000)
            host._bind_original_transport_deadline()
            with self.assertRaisesRegex(fl.FirstLightRefusal, "^NATIVE_ADMISSION_HOLD$"):
                host.stage_submission(fl.MODEL, fl.PROMPT)
            with self.assertRaisesRegex(fl.FirstLightRefusal, "^NATIVE_ADMISSION_HOLD$"):
                host.submit(fl.PROMPT)
            with self.assertRaisesRegex(fl.FirstLightRefusal, "^NATIVE_ADMISSION_HOLD$"):
                list(host._native_stream())
            self.assertIsNone(host._prepared)
            self.assertIsNone(host._db)
            self.assertFalse(host._post_spent)
            host.close()

    def test_native_post_recheck_remains_held(self):
        host = fl.RealLocalTrialHost(endpoint="http://127.0.0.1:22114")
        try:
            with self.assertRaisesRegex(fl.FirstLightRefusal, "^NATIVE_ADMISSION_HOLD$"):
                host._before_original_post(None)
            self.assertFalse(host._post_spent)
            self.assertIsNone(host._db)
        finally:
            host.close()

    def test_canonical_snapshot_runs_inside_original_reservation(self):
        peer, transport = self.peer([packet("READY", done=True)])
        host = fl.FirstLightTrialHost(test_transport=transport)
        self.addCleanup(lambda: None if host._closed else host.close())
        op = host.submit(fl.PROMPT)
        original = b3.first_light_snapshot_in_transaction
        checked = []

        def observe(journal, requested, *, current, approved_prompt):
            self.assertTrue(host._db.in_transaction)
            self.assertEqual(requested, op.context_ref)
            self.assertEqual(current, requested)
            self.assertEqual(approved_prompt, fl.PROMPT)
            self.assertEqual(host._db.execute(
                "SELECT count(*) FROM forest_attempts_b3").fetchone(), (0,))
            snapshot = original(journal, requested, current=current,
                                approved_prompt=approved_prompt)
            checked.append(snapshot.transport_messages())
            return snapshot

        with patch.object(b3, "first_light_snapshot_in_transaction", side_effect=observe), \
             patch.object(b3, "snapshot_in_transaction", side_effect=AssertionError("fallback")):
            frames = list(host.run_internal())
        self.assertEqual(checked, [[{"role": "user", "content": fl.PROMPT}]])
        self.assertEqual(frames[-1].payload["event"], "COMMITTED")
        self.assertEqual(len(peer.observed), 1)
        self.assertEqual(host.local_outcome(), "COMMITTED_LOCAL")

    def test_first_light_bridge_refuses_legacy_context_and_default_transport(self):
        host = fl.FirstLightTrialHost(test_transport=lambda **kw: iter(()))
        op = host.submit(fl.PROMPT)
        try:
            from session_journal_v0 import ForestSessionJournal
            journal = ForestSessionJournal(host._db)
            with self.assertRaisesRegex(b3.BridgeRefusal, "FIRST_LIGHT_TEST_TRANSPORT_REQUIRED"):
                b3.ForestTurnBridge(journal, clock_ms=host._tick,
                                    first_light_prompt=fl.PROMPT)
            bridge = b3.ForestTurnBridge(
                journal, clock_ms=host._tick, streamer=lambda **kw: iter(()),
                first_light_prompt=fl.PROMPT)
            ref = op.context_ref
            with self.assertRaisesRegex(b3.BridgeRefusal, "CONTEXT_REQUIRED"):
                list(bridge.exchange(owner=fl.OWNER, session_id=ref.session_id,
                                     expected_revision=1, model=fl.MODEL))
            self.assertEqual(host._db.execute(
                "SELECT count(*) FROM forest_attempts_b3").fetchone(), (0,))
        finally:
            host.close()

    def test_original_iterator_rejects_foreign_resume_and_close(self):
        peer, transport = self.peer([packet("READY", done=True)])
        host = fl.FirstLightTrialHost(test_transport=transport)
        host.submit(fl.PROMPT)
        gen = host.run_internal()
        rejected = []

        def foreign():
            for action in (lambda: next(gen), gen.close):
                try:
                    action()
                except fl.FirstLightRefusal as exc:
                    rejected.append(str(exc))

        def check_foreign():
            thread = threading.Thread(target=foreign)
            thread.start()
            thread.join(timeout=2)
            self.assertFalse(thread.is_alive())

        try:
            check_foreign()  # even before first next
            self.assertEqual(next(gen).payload["event"], "REQUESTED")
            self.assertEqual(next(gen).payload["event"], "RESERVED")
            check_foreign()  # paused at original durable reservation
            self.assertEqual(rejected, ["OWNER_ACTION_UNAVAILABLE"] * 4)
            self.assertEqual(peer.observed, [])
            self.assertEqual(host._db.execute(
                "SELECT status FROM forest_attempts_b3").fetchall(),
                [("RESERVED",)])
            self.assertEqual(list(gen)[-1].payload["event"], "COMMITTED")
            self.assertEqual(host.local_outcome(), "COMMITTED_LOCAL")
            self.assertEqual(len(peer.observed), 1)
        finally:
            gen.close()
            host.close()

    def test_close_unstarted_original_spends_iterator_without_dispatch(self):
        calls = []
        host = fl.FirstLightTrialHost(test_transport=lambda **kw: calls.append(kw))
        host.submit(fl.PROMPT)
        gen = host.run_internal()
        try:
            with self.assertRaisesRegex(fl.FirstLightRefusal, "TRIAL_ALREADY_USED"):
                host.run_internal()
            with self.assertRaisesRegex(fl.FirstLightRefusal, "ORIGINAL_ACTIVE"):
                host.close()
            gen.close()
            gen.close()
            self.assertEqual(host.phase, "UNKNOWN_HOLD")
            self.assertEqual(host.local_outcome(), "UNKNOWN_HOLD")
            self.assertEqual(list(gen), [])
            self.assertEqual(host._db.execute(
                "SELECT count(*) FROM forest_attempts_b3").fetchone(), (0,))
            with self.assertRaisesRegex(fl.FirstLightRefusal, "TRIAL_ALREADY_USED"):
                host.run_internal()
            self.assertEqual(calls, [])
        finally:
            gen.close()
            host.close()

    def test_worker_close_early_does_not_allow_retry(self):
        calls = []
        host = fl.FirstLightTrialHost(test_transport=lambda **kw: calls.append(kw))
        host.submit(fl.PROMPT)
        gen = host.run_internal()
        try:
            self.assertEqual(next(gen).payload["event"], "REQUESTED")
            self.assertEqual(next(gen).payload["event"], "RESERVED")
            gen.close()
            self.assertEqual(host.phase, "UNKNOWN_HOLD")
            self.assertEqual(host.local_outcome(), "ABORTED_LOCAL")
            with self.assertRaisesRegex(fl.FirstLightRefusal, "TRIAL_ALREADY_USED"):
                host.submit(fl.PROMPT)
            self.assertEqual(calls, [])
        finally:
            gen.close()
            host.close()


    def test_native_response_diagnostic_uses_only_fixed_labels(self):
        # Isolated owner-side unit fixture; no actual admission or socket.
        for original, expected in (
                ("OLLAMA_HTTP_ERROR", "R14_OLLAMA_HTTP_ERROR"),
                ("OLLAMA_STREAM_TRUNCATED", "R14_OLLAMA_STREAM_TRUNCATED"),
                ("fixture-private-string", "R14_TRANSPORT_REFUSED")):
            host = fl.RealLocalTrialHost(endpoint="http://127.0.0.1:11434")
            host._prepared = object()
            def refused(**kwargs):
                raise fl.ChatRefusal(original)
                yield
            with patch.object(host, "_require_native_admission"), \
                 patch.object(host, "_verify_original_reservation"), \
                 patch.object(host, "_check_original_transport_deadline",
                              return_value=1), \
                 patch.object(fl, "stream_chat", side_effect=refused):
                with self.assertRaises(fl.ChatRefusal):
                    list(host._native_stream())
            self.assertEqual(host.native_failure_code(), expected)
            host.close()

    def test_native_diagnostic_distinguishes_exhaustion_and_incomplete(self):
        host = fl.RealLocalTrialHost(endpoint="http://127.0.0.1:11434")
        host._prepared = object()
        def fake(**kwargs):
            yield {"event": "STARTED"}
            yield {"event": "COMPLETE", "text": "READY"}
        with patch.object(host, "_require_native_admission"), \
             patch.object(host, "_verify_original_reservation"), \
             patch.object(host, "_check_original_transport_deadline",
                          return_value=1), \
             patch.object(fl, "stream_chat", side_effect=fake):
            stream = host._native_stream()
            self.assertEqual(next(stream)["event"], "STARTED")
            self.assertEqual(host.native_failure_code(), "R14_STREAM_NOT_COMPLETE")
            list(stream)
            self.assertEqual(host.native_failure_code(),
                             "R14_STREAM_EXHAUSTED_NO_COMMIT")
        host.close()

if __name__ == "__main__":
    unittest.main()
