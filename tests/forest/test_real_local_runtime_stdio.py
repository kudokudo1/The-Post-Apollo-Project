"""Real held Runtime subprocess, no mock provider or native authorization."""
import json
import os
from pathlib import Path
import subprocess
import sys
import unittest
import tempfile
import select
import time

ROOT = Path(__file__).resolve().parents[2]
SCRIPTS = ROOT / "scripts/forest"
sys.path.insert(0, str(SCRIPTS))
from real_local_runtime_stdio import decode, Refusal, INPUT_CAP
from first_light_trial_host import MODEL, PROMPT


def frame(seq, op, data):
    return json.dumps(dict(seq=seq, op=op, data=data),
                      ensure_ascii=True, separators=(",", ":")).encode() + b"\n"


class RealStdioTests(unittest.TestCase):
    def test_cumulative_budget_uses_original_wire_and_clock(self):
        from unittest.mock import patch
        from real_local_runtime_stdio import Pipe, TOTAL_CAP, ACTIONS
        # Exercise the actual accounting methods without altering process FDs.
        with patch("real_local_runtime_stdio.os.set_blocking"), \
             patch("real_local_runtime_stdio.time.monotonic_ns", return_value=100_000_000_000) as clock:
            pipe = Pipe()
            pipe.charge(160)
            pipe.begin_action(1)
            remaining = pipe.remaining_budget()
            self.assertEqual(remaining, {"bytes": TOTAL_CAP-160,
                                        "actions": ACTIONS-1, "milliseconds": 180000})
            cleanup = {"bytes": 1024, "actions": 4, "milliseconds": 10000}
            turn = {k: remaining[k]-cleanup[k] for k in remaining}
            self.assertTrue(pipe.fits_continuation_budget(turn, cleanup))
            for k in turn:
                self.assertFalse(pipe.fits_continuation_budget(
                    {**turn, k: turn[k]+1}, cleanup))
            self.assertFalse(pipe.fits_continuation_budget({**turn, "bytes": True}, cleanup))
            self.assertFalse(pipe.fits_continuation_budget(turn, {**cleanup, "bytes": 0}))
            pipe.charge(1)
            pipe.begin_action(2)
            self.assertFalse(pipe.fits_continuation_budget(turn, cleanup))
            with self.assertRaises(Refusal):
                pipe.begin_action(2)
            clock.return_value = 280_000_000_000
            self.assertIsNone(pipe.remaining_budget())
            self.assertFalse(pipe.fits_continuation_budget(turn, cleanup))

    def test_nonrenewable_reservation_and_cleanup_boundary(self):
        from unittest.mock import patch
        from real_local_runtime_stdio import Pipe
        with patch("real_local_runtime_stdio.os.set_blocking"), \
             patch("real_local_runtime_stdio.time.monotonic_ns", return_value=100_000_000_000) as clock:
            pipe = Pipe()
            pipe.charge(160)
            pipe.begin_action(1)
            turn = {"bytes": 1000, "actions": 4, "milliseconds": 1000}
            cleanup = {"bytes": 500, "actions": 2, "milliseconds": 10000}
            reservation = pipe.reserve_continuation_budget(turn, cleanup)
            self.assertIsNotNone(reservation)
            self.assertIsNone(pipe.reserve_continuation_budget(turn, cleanup))
            self.assertIsNone(pipe.remaining_budget())
            turn["bytes"] = 500000
            self.assertEqual(reservation.turn.bytes, 1160)
            pipe.charge(1000)
            with self.assertRaises(Refusal):
                pipe.charge(1)
            for seq in range(2, 6):
                pipe.begin_action(seq)
            with self.assertRaises(Refusal):
                pipe.begin_action(6)
            from dataclasses import replace
            self.assertFalse(pipe.begin_reserved_cleanup(replace(reservation)))
            self.assertTrue(pipe.begin_reserved_cleanup(reservation))
            self.assertFalse(pipe.begin_reserved_cleanup(reservation))
            pipe.charge(500)
            pipe.begin_action(6)
            pipe.begin_action(7)
            with self.assertRaises(Refusal):
                pipe.charge(1)
            clock.return_value = reservation.cleanup.deadline_ns
            with self.assertRaises(Refusal):
                pipe._check_reserved(0, 0)

    def test_expired_reservation_cannot_enter_cleanup(self):
        from unittest.mock import patch
        from real_local_runtime_stdio import Pipe
        with patch("real_local_runtime_stdio.os.set_blocking"), \
             patch("real_local_runtime_stdio.time.monotonic_ns", return_value=100_000_000_000) as clock:
            pipe = Pipe()
            budget = {"bytes": 1000, "actions": 4, "milliseconds": 1000}
            reservation = pipe.reserve_continuation_budget(budget, budget)
            clock.return_value = reservation.turn.deadline_ns
            with self.assertRaises(Refusal):
                pipe.begin_reserved_cleanup(reservation)
            self.assertFalse(pipe._cleanup_only)
            self.assertIsNone(pipe.reserve_continuation_budget(budget, budget))

    def test_actual_worker_carries_original_pipe_deadline_to_host(self):
        from unittest.mock import patch
        from real_local_runtime_stdio import Pipe, Worker
        with patch("real_local_runtime_stdio.os.set_blocking"):
            pipe = Pipe()
        worker = Worker(owner_lifetime_deadline_ns=pipe.end_ns)
        try:
            host = worker.bridge._runtime._host
            self.assertEqual(host._owner_lifetime_deadline_ns, pipe.end_ns)
            self.assertIsNone(host._transport_deadline_ns)
            self.assertEqual(worker.command("HELLO", {})["admission"], "HOLD")
            self.assertTrue(worker.command("OBSERVE", {"epoch": 1}))
            self.assertEqual(worker.command("SUBMIT_BEGIN", dict(
                epoch=1, model=MODEL, prompt=PROMPT)), "PENDING")
            worker.pending.result(timeout=5)
            self.assertEqual(worker.command("SUBMIT_POLL", {}), "HELD")
            self.assertIsNone(host._transport_deadline_ns)
            self.assertIsNone(host._db)
            self.assertEqual(worker.command("CLOSE", {}), "UNKNOWN_HOLD")
        finally:
            worker.dispose()

    def test_codec_refuses_before_dispatch(self):
        for raw in (
            b'{"seq":1,"seq":1,"op":"OBSERVE","data":{"epoch":1}}\n',
            b'{"seq":1,"op":"OBSERVE","data":{"epoch":true}}\n',
            b'{"seq":1,"op":"OBSERVE","data":{"epoch":1e999}}\n',
            b'{"seq":1,"op":"OBSERVE","data":{"epoch":1,"extra":1}}\n',
            frame(2,"OBSERVE",{"epoch":1}),
            b"[" * 12 + b"]" * 12 + b"\n",
            b"x" * INPUT_CAP + b"\n",
            frame(1,"SUBMIT_BEGIN",dict(epoch=1,model=MODEL,prompt="☀"*1366)),
        ):
            with self.subTest(raw=raw[:40]), self.assertRaises(Refusal):
                decode(raw,1)
        prompt = "Public café ☀"
        self.assertEqual(decode(frame(1,"SUBMIT_BEGIN",dict(
            epoch=1, model=MODEL, prompt=prompt)),1)[1]["prompt"],prompt)

    def test_worker_rejected_commands_preserve_attachment(self):
        # Command-state translation only; no provider or native admission.
        from unittest.mock import Mock
        from real_local_runtime_stdio import Worker
        worker = Worker.__new__(Worker)
        worker.bridge = Mock()
        worker.kind = worker.pending = None
        worker.observed_epoch = 3
        worker.attached = True
        corr = {"token": "a" * 32}
        worker.bridge.observe.return_value = False
        self.assertFalse(worker.command("OBSERVE", {"epoch": 2}))
        self.assertTrue(worker.attached)
        worker.bridge.observe.return_value = True
        self.assertTrue(worker.command("OBSERVE", {"epoch": 3}))
        self.assertTrue(worker.attached)
        worker.bridge.attach.return_value = False
        self.assertFalse(worker.command("ATTACH", {"correlation": corr}))
        self.assertTrue(worker.attached)
        worker.bridge.withdraw.return_value = False
        self.assertFalse(worker.command("WITHDRAW", {"correlation": corr}))
        self.assertTrue(worker.attached)
        self.assertTrue(worker.command("OBSERVE", {"epoch": 4}))
        self.assertFalse(worker.attached)
        self.assertEqual(worker.observed_epoch, 4)
        worker.bridge.attach.return_value = True
        self.assertTrue(worker.command("ATTACH", {"correlation": corr}))
        worker.bridge.withdraw.return_value = True
        self.assertTrue(worker.command("WITHDRAW", {"correlation": corr}))
        self.assertFalse(worker.attached)
        self.assertIsNone(worker.observed_epoch)

    def test_pending_cancel_fences_late_acceptance_and_closes_on_owner(self):
        # Control-path unit witness; no native provider or admission.
        import threading
        from unittest.mock import Mock
        from concurrent.futures import ThreadPoolExecutor
        from real_local_runtime_stdio import Worker
        worker = Worker.__new__(Worker)
        worker.pool = ThreadPoolExecutor(max_workers=1)
        worker.bridge = Mock()
        worker.kind = worker.pending = worker.submit_epoch = None
        worker.observed_epoch = 3
        worker.attached = worker.closed = worker.cancel_requested = False
        entered, release = threading.Event(), threading.Event()
        threads = []
        def submit(*args):
            threads.append(threading.current_thread())
            entered.set()
            if not release.wait(5):
                raise RuntimeError("test deadline")
            return {"accepted": True, "correlation": {"token": "a" * 32}}
        def close():
            threads.append(threading.current_thread())
            return "UNKNOWN_HOLD"
        worker.bridge.submit.side_effect = submit
        worker.bridge.close.side_effect = close
        try:
            self.assertEqual(worker.command("SUBMIT_BEGIN", dict(
                epoch=2, model=MODEL, prompt=PROMPT)), "REFUSED")
            self.assertEqual(worker.command("SUBMIT_BEGIN", dict(
                epoch=3, model=MODEL, prompt=PROMPT)), "PENDING")
            self.assertTrue(entered.wait(2))
            self.assertEqual(worker.command("SUBMIT_CANCEL", {"epoch": 2}), "REFUSED")
            self.assertEqual(worker.command("SUBMIT_CANCEL", {"epoch": 3}), "CANCEL_REQUESTED")
            self.assertEqual(worker.command("SUBMIT_POLL", {}), "PENDING")
            self.assertEqual(worker.command("ATTACH", {"correlation": {"token": "a" * 32}}), "PENDING")
            worker.bridge.attach.assert_not_called()
            worker.bridge.advance.assert_not_called()
            release.set()
            worker.pending.result(timeout=3)
            self.assertEqual(worker.command("SUBMIT_POLL", {}), "PENDING")
            worker.pending.result(timeout=3)
            self.assertEqual(worker.command("SUBMIT_POLL", {}), "UNKNOWN_HOLD")
            self.assertTrue(worker.closed)
            self.assertEqual(len(threads), 2)
            self.assertIs(threads[0], threads[1])
            self.assertIsNot(threads[0], threading.current_thread())
            worker.bridge.close.assert_called_once()
        finally:
            release.set()
            worker.pool.shutdown(wait=True)

    def test_cancel_frame_requires_exact_positive_epoch(self):
        self.assertEqual(decode(frame(1, "SUBMIT_CANCEL", {"epoch": 3}), 1),
                         ("SUBMIT_CANCEL", {"epoch": 3}))
        for data in ({}, {"epoch": True}, {"epoch": 0}, {"epoch": 3, "extra": 1}):
            with self.assertRaises(Refusal):
                decode(frame(1, "SUBMIT_CANCEL", data), 1)

    def launch(self, home, *args):
        return subprocess.Popen([sys.executable,"-I","-B","-u",
            str(SCRIPTS/"real_local_runtime_stdio.py"),*args],
            cwd=home, env={"HOME":home,"TMPDIR":home,"LANG":"C.UTF-8"},
            stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE)

    def test_actual_child_held_submit_and_clean_close(self):
        with tempfile.TemporaryDirectory() as home, self.launch(home) as p:
            seq = 0
            def command(op, **data):
                nonlocal seq
                seq += 1
                p.stdin.write(frame(seq,op,data)); p.stdin.flush()
                self.assertTrue(select.select([p.stdout],[],[],5)[0])
                reply = json.loads(p.stdout.readline(100001))
                self.assertEqual(reply["seq"],seq)
                return reply["result"]
            try:
                hello = command("HELLO")
                self.assertEqual(set(hello), {"protocol", "ownerId", "sessionId",
                                              "admission", "nextTurnAllowed"})
                self.assertEqual(hello["protocol"], 1)
                self.assertRegex(hello["ownerId"], r"^[0-9a-f]{32}$")
                self.assertIsNone(hello["sessionId"])
                self.assertEqual(hello["admission"], "HOLD")
                self.assertIs(hello["nextTurnAllowed"], False)
                self.assertTrue(command("OBSERVE",epoch=1))
                self.assertEqual(command("SUBMIT_BEGIN",epoch=1,model=MODEL,prompt=PROMPT),"PENDING")
                end = time.monotonic()+4
                while True:
                    result = command("SUBMIT_POLL")
                    if result != "PENDING": break
                    self.assertLess(time.monotonic(),end)
                    time.sleep(.02)
                self.assertEqual(result,"HELD")
                corr = {"token":"a"*32}
                self.assertFalse(command("ATTACH",correlation=corr))
                self.assertIsNone(command("TAKE",correlation=corr))
                self.assertFalse(command("STOP",correlation=corr))
                self.assertTrue(command("OBSERVE",epoch=2))
                # Verify actual child and parent use the same expanded,
                # finite action budget. No additional submission or provider.
                for _ in range(300):
                    self.assertTrue(command("OBSERVE",epoch=2))
                self.assertGreater(seq,256)
                self.assertEqual(command("CLOSE"),"UNKNOWN_HOLD")
                self.assertEqual(p.wait(timeout=5),0)
                self.assertEqual(p.stdout.read(),b"")
                self.assertEqual(p.stderr.read(),b"")
                self.assertEqual(os.listdir(home),[])
            finally:
                if p.poll() is None: p.kill(); p.wait(timeout=5)

    def test_v2_exact_fields_and_no_mixed_version(self):
        self.assertEqual(decode(frame(1,"HELLO",{"version":2}),1),
                         ("HELLO",{"version":2}))
        for version in (1, True, 3, "2"):
            with self.assertRaises(Refusal):
                decode(frame(1,"HELLO",{"version":version}),1)
        original = dict(epoch=1,model=MODEL,prompt=PROMPT,
                        expectedRevision=0,previousSettlementRef=None)
        self.assertEqual(decode(frame(3,"SUBMIT_BEGIN",original),3,protocol=2),
                         ("SUBMIT_BEGIN",original))
        for bad in ({**original,"expectedRevision":False},
                    {**original,"previousSettlementRef":"a"*32},
                    {**original,"prompt":"different"},
                    {k:v for k,v in original.items() if k!="expectedRevision"}):
            with self.assertRaises(Refusal):
                decode(frame(3,"SUBMIT_BEGIN",bad),3,protocol=2)
        with self.assertRaises(Refusal):
            decode(frame(3,"SUBMIT_BEGIN",original),3)
        corr = {"token":"a"*32}
        for op, data in (("SETTLE_BEGIN",{"correlation":corr}),
                         ("SETTLE_POLL",{}),
                         ("SUCCESSOR_READY",{"correlation":corr})):
            self.assertEqual(decode(frame(3,op,data),3,protocol=2),(op,data))
            with self.assertRaises(Refusal):
                decode(frame(3,op,data),3,protocol=1)
            with self.assertRaises(Refusal):
                decode(frame(3,op,{**data,"ready":True}),3,protocol=2)
        with self.assertRaises(Refusal):
            decode(frame(3,"SETTLE_BEGIN",{"correlation":{"token":"a"}}),3,protocol=2)

    def test_actual_v2_child_held_and_no_successor(self):
        from first_light_trial_host import FOLLOWUP_PROMPTS
        with tempfile.TemporaryDirectory() as home, self.launch(home) as p:
            seq = 0
            def command(op, **data):
                nonlocal seq
                seq += 1
                p.stdin.write(frame(seq,op,data));p.stdin.flush()
                self.assertTrue(select.select([p.stdout],[],[],5)[0])
                reply = json.loads(p.stdout.readline(100001))
                self.assertEqual(reply["seq"],seq)
                return reply["result"]
            try:
                hello = command("HELLO",version=2)
                self.assertEqual(hello["protocol"],2)
                self.assertEqual(hello["admission"],"HOLD")
                self.assertIsNone(hello["sessionId"])
                self.assertIs(hello["nextTurnAllowed"],False)
                self.assertTrue(command("OBSERVE",epoch=1))
                self.assertEqual(command("SUBMIT_BEGIN",epoch=1,model=MODEL,
                    prompt=PROMPT,expectedRevision=0,previousSettlementRef=None),"PENDING")
                end = time.monotonic()+4
                while True:
                    result = command("SUBMIT_POLL")
                    if result != "PENDING": break
                    self.assertLess(time.monotonic(),end)
                    time.sleep(.02)
                self.assertEqual(result,"HELD")
                corr = {"token":"a"*32}
                self.assertEqual(command("SETTLE_BEGIN",correlation=corr),"UNKNOWN_HOLD")
                self.assertEqual(command("SETTLE_POLL"),"REFUSED")
                self.assertEqual(command("SUCCESSOR_READY",correlation=corr),"UNKNOWN_HOLD")
                self.assertTrue(command("OBSERVE",epoch=2))
                self.assertEqual(command("SUBMIT_BEGIN",epoch=2,model=MODEL,
                    prompt=FOLLOWUP_PROMPTS[0],expectedRevision=2,
                    previousSettlementRef="a"*32),"REFUSED")
                self.assertEqual(command("CLOSE"),"UNKNOWN_HOLD")
                self.assertEqual(p.wait(timeout=5),0)
                self.assertEqual(p.stdout.read(),b"")
                self.assertEqual(p.stderr.read(),b"")
                self.assertEqual(os.listdir(home),[])
            finally:
                if p.poll() is None: p.kill();p.wait(timeout=5)

    def test_actual_child_identity_is_unique_and_hello_cannot_repeat(self):
        ids = []
        with tempfile.TemporaryDirectory() as home:
            for _ in range(2):
                with self.launch(home) as p:
                    out, err = p.communicate(frame(1, "HELLO", {}) +
                                             frame(2, "HELLO", {}), timeout=5)
                    self.assertEqual(p.returncode, 2)
                    self.assertEqual(err, b"")
                    replies = out.splitlines()
                    self.assertEqual(len(replies), 1)
                    ids.append(json.loads(replies[0])["result"]["ownerId"])
            self.assertNotEqual(ids[0], ids[1])
            self.assertEqual(os.listdir(home), [])

    def test_malformed_and_extra_argv_fail_closed(self):
        with tempfile.TemporaryDirectory() as home:
            for args, raw in [((), frame(2,"OBSERVE",{"epoch":1})),
                              ((), frame(1,"OBSERVE",{"epoch":1})),
                              ((), frame(1,"HELLO",{"extra":1})),
                              (("endpoint",), b""),
                              ((), b"x"*(INPUT_CAP+1)+b"\n")]:
                with self.launch(home,*args) as p:
                    out, err = p.communicate(raw,timeout=5)
                    self.assertEqual((p.returncode,out,err),(2,b"",b""))


if __name__ == "__main__":
    unittest.main()
