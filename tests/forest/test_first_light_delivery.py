"""FL5 actual owner delivery path; disposable B2 peer, no native grants."""
import sys
import json
import subprocess
from unittest.mock import patch
from http.server import ThreadingHTTPServer
import threading
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts/forest"))
from first_light_delivery import (FirstLightDelivery, RealLocalDelivery,
    RealLocalRequestBridge, TrialSnapshot, DeliveryRefusal)
from first_light_trial_host import PROMPT, MODEL, FOLLOWUP_PROMPTS
import test_first_light_trial_host as host_tests
from test_ollama_chat_transport import packet


class DeliveryTests(unittest.TestCase):
    peer = host_tests.FirstLightHostTests.peer

    def setup_trial(self, lines):
        peer, transport = self.peer(lines)
        d = FirstLightDelivery(test_transport=transport)
        self.addCleanup(d.close)
        view = object()
        d.observe_view(view)
        d.submit(view, PROMPT)
        return d, view, peer

    def finish(self, d):
        for _ in range(12):
            if d.owner_outcome()[0] in ("LOCAL_COMMITTED", "UNKNOWN_HOLD"):
                return
            d.advance()
        self.fail("trial did not finish")

    def test_real_held_submit_never_attaches_or_retargets(self):
        with patch("first_light_trial_host.sqlite3.connect",
                   side_effect=AssertionError("storage")), \
             patch("first_light_trial_host.stream_chat",
                   side_effect=AssertionError("network")):
            d = RealLocalDelivery(endpoint="http://127.0.0.1:22114")
            self.assertEqual(d.submit(MODEL, PROMPT, 1), "REFUSED")
            self.assertTrue(d.observe(1))
            self.assertEqual(d.submit(MODEL, "changed text", 1), "REFUSED")
            self.assertEqual(d.submit(MODEL, PROMPT, 1), "HELD")
            self.assertIsNone(d.owner_commit_reference())
            self.assertIsNone(d.take(1))
            self.assertEqual(d.stop(1), "STOP_UNAVAILABLE")
            self.assertTrue(d.withdraw(1))
            self.assertFalse(d.observe(1))
            self.assertTrue(d.observe(2))
            self.assertEqual(d.submit(MODEL, PROMPT, 1), "REFUSED")
            self.assertFalse(d.withdraw(1))
            self.assertIsNone(d.take(2))
            self.assertEqual(d.submit(MODEL, PROMPT, 2), "HELD")
            self.assertEqual(d.close(), "UNKNOWN_HOLD")

    def test_bridge_actual_hold_has_no_correlation_or_effect(self):
        with patch("first_light_trial_host.sqlite3.connect",
                   side_effect=AssertionError("storage")), \
             patch("first_light_trial_host.stream_chat",
                   side_effect=AssertionError("network")):
            bridge = RealLocalRequestBridge(endpoint="http://127.0.0.1:22114")
            self.assertTrue(bridge.observe(1))
            self.assertEqual(bridge.submit(MODEL, PROMPT, 1), "HELD")
            self.assertIsNone(bridge.owner_original_acceptance())
            self.assertIsNone(bridge.owner_local_evidence(None))
            self.assertFalse(bridge.attach({"token": "x"}))
            self.assertIsNone(bridge.take({"token": "x"}))
            self.assertFalse(bridge.stop({"token": "x"}))
            self.assertTrue(bridge.observe(2))
            self.assertEqual(bridge.submit(MODEL, PROMPT, 2), "REFUSED")
            self.assertEqual(bridge.close(), "UNKNOWN_HOLD")

    def test_bridge_correlation_attach_and_stop_ordering_only(self):
        # Strictly a unit test of translation, no actual admission or provider.
        from unittest.mock import Mock
        bridge = RealLocalRequestBridge()
        original = bridge._runtime
        original.close()
        fake = Mock(spec=RealLocalDelivery)
        bridge._runtime = fake
        fake.observe.return_value = True
        fake.submit.return_value = "ACCEPTED"
        fake.stop.return_value = "STOP_LATCHED"
        self.assertTrue(bridge.observe(1))
        result = bridge.submit(MODEL, PROMPT, 1)
        self.assertIs(result["accepted"], True)
        corr = result["correlation"]
        acceptance = bridge.owner_original_acceptance()
        self.assertEqual((acceptance.epoch, acceptance.token), (1, corr["token"]))
        self.assertFalse(hasattr(acceptance, "settled"))
        self.assertFalse(hasattr(acceptance, "nextTurnAllowed"))
        from dataclasses import replace
        self.assertIsNone(bridge.owner_local_evidence(replace(acceptance)))
        fake.owner_commit_reference.assert_not_called()
        fake.owner_commit_reference.return_value = None
        self.assertIsNone(bridge.owner_local_evidence(acceptance))
        foreign = []
        def read_foreign():
            for action in (bridge.owner_original_acceptance,
                           lambda: bridge.owner_local_evidence(acceptance),
                           bridge.close):
                try:
                    action()
                except DeliveryRefusal as exc:
                    foreign.append(str(exc))
        worker = threading.Thread(target=read_foreign)
        worker.start()
        worker.join(timeout=2)
        self.assertFalse(worker.is_alive())
        self.assertEqual(foreign, ["OWNER_ACTION_UNAVAILABLE"] * 3)
        self.assertIs(bridge.owner_original_acceptance(), acceptance)
        fake.submit.assert_called_once_with(MODEL, PROMPT, 1)
        self.assertIsNone(bridge.take(corr))
        fake.take.assert_not_called()
        self.assertFalse(bridge.attach({"token": "wrong"}))
        self.assertTrue(bridge.attach(corr))
        self.assertFalse(bridge.attach(corr))
        fake.take.return_value = TrialSnapshot(1,"PREPARED","","UNKNOWN_HOLD",False)
        self.assertEqual(bridge.take(corr), {"epoch":1,"correlation":corr,
            "snapshot":{"sequence":1,"status":"PREPARED","text":"",
                        "local_outcome":"UNKNOWN_HOLD","provisional":False,
                        "native_admitted":False}})
        self.assertFalse(bridge.stop({"token":"wrong"}))
        self.assertTrue(bridge.stop(corr))
        self.assertFalse(bridge.stop(corr))
        fake.stop.assert_called_once_with(1)
        fake.take.return_value = TrialSnapshot(2,"STOP_REQUESTED","","UNKNOWN_HOLD",False)
        self.assertIsNone(bridge.take(corr))
        fake.take.return_value = TrialSnapshot(3,"UNKNOWN_HOLD","","ABORTED_LOCAL",False)
        self.assertEqual(bridge.take(corr)["snapshot"]["local_outcome"],"ABORTED_LOCAL")
        self.assertIsNone(bridge.take(corr))
        self.assertTrue(bridge.observe(2))
        fake.withdraw.assert_called_once_with(1)
        self.assertFalse(bridge.withdraw(corr))
        self.assertIs(bridge.owner_original_acceptance(), acceptance)
        self.assertIsNone(bridge.owner_local_evidence(acceptance))
        self.assertEqual(bridge.submit(MODEL,PROMPT,2),"REFUSED")
        bridge.close()
        self.assertIsNone(bridge.owner_original_acceptance())
        self.assertIsNone(bridge.owner_local_evidence(acceptance))

    def test_bridge_stale_observe_preserves_original_custody(self):
        from unittest.mock import Mock
        bridge = RealLocalRequestBridge()
        bridge._runtime.close()
        runtime = Mock(spec=RealLocalDelivery)
        bridge._runtime = runtime
        runtime.observe.return_value = True
        runtime.submit.return_value = "ACCEPTED"
        runtime.stop.return_value = "STOP_LATCHED"
        self.assertTrue(bridge.observe(3))
        corr = bridge.submit(MODEL, PROMPT, 3)["correlation"]
        self.assertTrue(bridge.attach(corr))
        self.assertTrue(bridge.observe(3))
        for epoch in (1, 2, True, 0):
            self.assertFalse(bridge.observe(epoch))
        runtime.withdraw.assert_not_called()
        runtime.observe.assert_called_once_with(3)
        self.assertTrue(bridge.stop(corr))
        runtime.stop.assert_called_once_with(3)
        self.assertTrue(bridge.withdraw(corr))
        self.assertFalse(bridge.observe(3))
        self.assertTrue(bridge.observe(4))
        self.assertFalse(bridge.observe(3))
        runtime.withdraw.assert_called_once_with(3)
        bridge.close()

    def test_bridge_token_failure_precedes_original_effect(self):
        from unittest.mock import Mock
        bridge = RealLocalRequestBridge()
        bridge._runtime.close()
        runtime = Mock(spec=RealLocalDelivery)
        bridge._runtime = runtime
        runtime.observe.return_value = True
        self.assertTrue(bridge.observe(1))
        with patch("first_light_delivery.secrets.token_hex",
                   side_effect=RuntimeError("entropy unavailable")):
            self.assertEqual(bridge.submit(MODEL, PROMPT, 1), "UNKNOWN_HOLD")
        runtime.submit.assert_not_called()
        self.assertEqual(bridge.submit(MODEL, PROMPT, 1), "REFUSED")
        bridge.close()

    def test_bridge_unknown_submit_cannot_retry(self):
        from unittest.mock import Mock
        bridge = RealLocalRequestBridge()
        bridge._runtime.close()
        fake = Mock(spec=RealLocalDelivery)
        bridge._runtime = fake
        fake.observe.return_value = True
        fake.submit.side_effect = RuntimeError("uncertain")
        self.assertTrue(bridge.observe(1))
        self.assertEqual(bridge.submit(MODEL,PROMPT,1),"UNKNOWN_HOLD")
        self.assertIsNone(bridge.owner_original_acceptance())
        self.assertEqual(bridge.submit(MODEL,PROMPT,1),"REFUSED")
        fake.submit.assert_called_once()
        bridge.close()

    def test_actual_public_response_one_row_and_terminal_after_exhaustion(self):
        d, view, peer = self.setup_trial([packet("RE"), packet("ADY", done=True)])
        prepared = d.take(view)
        self.assertEqual(prepared.status, "PREPARED")
        self.assertFalse(prepared.native_admitted)
        self.assertIsNone(d.take(view))
        for _ in range(4):
            d.advance()
        partial = d.take(view)
        self.assertEqual((partial.text, partial.status, partial.provisional),
                         ("RE", "GENERATING", True))
        self.assertGreater(partial.sequence, prepared.sequence)
        self.finish(d)
        final = d.take(view)
        self.assertEqual((final.text, final.status, final.provisional, final.local_outcome),
                         ("READY", "LOCAL_COMMITTED", False, "COMMITTED_LOCAL"))
        self.assertFalse(final.native_admitted)
        self.assertGreater(final.sequence, partial.sequence)
        self.assertIsNone(d.take(view))
        self.assertEqual(len(peer.observed), 1)
        with self.assertRaisesRegex(DeliveryRefusal, "SUBMIT_UNAVAILABLE"):
            d.submit(view, PROMPT)

    def test_successive_delivery_uses_new_view_and_retains_original_session(self):
        d, view, peer = self.setup_trial([packet("READY", done=True)])
        session = d._host._session
        self.finish(d)
        terminal = d.take(view)
        self.assertEqual(terminal.status, "LOCAL_COMMITTED")
        old = view
        for prompt in FOLLOWUP_PROMPTS:
            view = object()
            d.observe_view(view)
            d.submit_next(old, view, prompt)
            self.assertIsNone(d.take(old))
            self.assertEqual(d.request_stop(old), "STOP_UNAVAILABLE")
            prepared = d.take(view)
            self.assertEqual((prepared.status, prepared.text,
                              prepared.native_admitted), ("PREPARED", "", False))
            self.assertGreater(prepared.sequence, terminal.sequence)
            self.assertIs(d._host._session, session)
            self.finish(d)
            terminal = d.take(view)
            self.assertEqual((terminal.status, terminal.text,
                              terminal.native_admitted), ("LOCAL_COMMITTED", "READY", False))
            self.assertGreater(terminal.sequence, prepared.sequence)
            old = view
        self.assertEqual(len(peer.observed), 3)
        self.assertEqual(peer.observed[-1][2]["messages"], [
            {"role": "user", "content": PROMPT},
            {"role": "assistant", "content": "READY"},
            {"role": "user", "content": FOLLOWUP_PROMPTS[0]},
            {"role": "assistant", "content": "READY"},
            {"role": "user", "content": FOLLOWUP_PROMPTS[1]}])
        self.assertEqual(session.db.execute(
            "SELECT revision FROM forest_sessions").fetchone(), (6,))

    def test_successor_requires_consumed_terminal_before_view_transition(self):
        d, view, peer = self.setup_trial([packet("READY", done=True)])
        self.finish(d)
        new = object()
        d.observe_view(new)
        with self.assertRaisesRegex(DeliveryRefusal, "SUCCESSOR_UNAVAILABLE"):
            d.submit_next(view, new, FOLLOWUP_PROMPTS[0])
        self.assertIsNone(d.take(view))
        self.assertIsNone(d.take(new))
        self.assertEqual(len(peer.observed), 1)

    def test_successor_transition_cannot_retarget_after_intervening_view(self):
        d, view, peer = self.setup_trial([packet("READY", done=True)])
        self.finish(d)
        self.assertEqual(d.take(view).status, "LOCAL_COMMITTED")
        new = object()
        d.observe_view(new)
        d.observe_view(None)
        d.observe_view(new)
        with self.assertRaisesRegex(DeliveryRefusal, "SUCCESSOR_UNAVAILABLE"):
            d.submit_next(view, new, FOLLOWUP_PROMPTS[0])
        self.assertEqual(len(peer.observed), 1)
        self.assertIsNone(d.take(new))

    def test_successor_stop_cannot_retarget_or_rearm_aborted_operation(self):
        d, view, peer = self.setup_trial([packet("part"), packet(" end", done=True)])
        self.finish(d)
        self.assertEqual(d.take(view).status, "LOCAL_COMMITTED")
        new = object()
        d.observe_view(new)
        d.submit_next(view, new, FOLLOWUP_PROMPTS[0])
        for _ in range(4):
            d.advance()
        self.assertEqual(d.request_stop(view), "STOP_UNAVAILABLE")
        self.assertEqual(d.request_stop(new), "STOP_LATCHED")
        self.finish(d)
        final = d.take(new)
        self.assertEqual((final.status, final.local_outcome),
                         ("UNKNOWN_HOLD", "ABORTED_LOCAL"))
        third = object()
        d.observe_view(third)
        with self.assertRaisesRegex(DeliveryRefusal, "SUCCESSOR_UNAVAILABLE"):
            d.submit_next(new, third, FOLLOWUP_PROMPTS[1])
        self.assertEqual(len(peer.observed), 2)

    def test_committed_delivery_requires_exact_persisted_utf8_body(self):
        d, view, peer = self.setup_trial([packet("RÉ"), packet("ADY", done=True)])
        self.finish(d)
        final = d.take(view)
        self.assertEqual((final.status, final.text, final.local_outcome),
                         ("LOCAL_COMMITTED", "RÉADY", "COMMITTED_LOCAL"))
        self.assertEqual(d._host._db.execute(
            "SELECT CAST(body AS BLOB) FROM forest_turns WHERE ordinal=2"
        ).fetchone(), ("RÉADY".encode("utf-8"),))
        self.assertEqual(len(peer.observed), 1)

    def test_mismatched_persisted_body_never_promotes_response(self):
        d, view, peer = self.setup_trial([packet("RE"), packet("ADY", done=True)])
        for _ in range(4):
            d.advance()
        self.assertEqual(d.take(view).text, "RE")
        actual_outcome = d._host.local_outcome
        checked = []

        def alter_before_original_readback():
            # Actual bridge has committed the exact original reply;
            # simulate unexpected local body change with metadata intact.
            db = d._host._db
            self.assertFalse(d._host._running)
            self.assertEqual(db.execute(
                "SELECT body FROM forest_turns WHERE ordinal=2"
            ).fetchone(), ("READY",))
            db.execute("UPDATE forest_turns SET body=? WHERE ordinal=2", ("other",))
            db.commit()
            checked.append(True)
            return actual_outcome()

        with patch.object(d._host, "local_outcome", side_effect=alter_before_original_readback):
            self.finish(d)
        self.assertEqual(checked, [True])
        final = d.take(view)
        self.assertEqual((final.status, final.local_outcome, final.text, final.provisional),
                         ("UNKNOWN_HOLD", "UNKNOWN_HOLD", "", False))
        self.assertEqual(d._host.local_outcome(), "UNKNOWN_HOLD")
        self.assertEqual(len(peer.observed), 1)
        with self.assertRaisesRegex(DeliveryRefusal, "SUBMIT_UNAVAILABLE"):
            d.submit(view, PROMPT)

    def test_queued_delta_withdrawal_and_aba_do_not_retarget_original(self):
        d, view, peer = self.setup_trial([packet("first"), packet(" last", done=True)])
        for _ in range(4):
            d.advance()
        replacement = object()
        d.observe_view(replacement)
        self.assertIsNone(d.take(view))
        self.assertIsNone(d.take(replacement))
        self.assertEqual(d.request_stop(replacement), "STOP_UNAVAILABLE")
        d.observe_view(view)
        self.assertIsNone(d.take(view))
        self.assertEqual(d.request_stop(view), "STOP_UNAVAILABLE")
        self.finish(d)
        self.assertEqual(d.owner_outcome(), ("LOCAL_COMMITTED", "COMMITTED_LOCAL"))
        self.assertIsNone(d.take(view))
        reference = d.owner_commit_reference()
        self.assertIs(reference.operation, d._operation)
        self.assertEqual(reference.attempt_id, d._attempt)
        self.assertEqual(reference.committed_revision, 2)
        self.assertIs(d.owner_commit_reference(), reference)
        self.assertEqual(len(peer.observed), 1)

    def test_owner_commit_reference_is_not_a_mailbox_or_successor_grant(self):
        d, view, peer = self.setup_trial([packet("READY", done=True)])
        self.assertIsNone(d.owner_commit_reference())
        self.finish(d)
        reference = d.owner_commit_reference()
        self.assertEqual(reference.committed_revision, 2)
        replacement = object()
        d.observe_view(replacement)
        self.assertIs(d.owner_commit_reference(), reference)
        self.assertIsNone(d.take(replacement))
        with self.assertRaisesRegex(DeliveryRefusal, "SUCCESSOR_UNAVAILABLE"):
            d.submit_next(view, replacement, FOLLOWUP_PROMPTS[0])
        self.assertEqual(len(peer.observed), 1)

    def test_owner_reference_loss_stays_held_even_if_body_restored(self):
        d, view, peer = self.setup_trial([packet("READY", done=True)])
        self.finish(d)
        reference = d.owner_commit_reference()
        self.assertEqual(d.take(view).status, "LOCAL_COMMITTED")
        db = d._host._db
        db.execute("UPDATE forest_turns SET body=? WHERE turn_id=?",
                   ("changed", reference.reply_turn_id))
        db.commit()
        self.assertIsNone(d.owner_commit_reference())
        self.assertEqual(d.owner_outcome(), ("UNKNOWN_HOLD", "UNKNOWN_HOLD"))
        db.execute("UPDATE forest_turns SET body=? WHERE turn_id=?",
                   ("READY", reference.reply_turn_id))
        db.commit()
        self.assertIsNone(d.owner_commit_reference())
        replacement = object()
        d.observe_view(replacement)
        with self.assertRaisesRegex(DeliveryRefusal, "SUCCESSOR_UNAVAILABLE"):
            d.submit_next(view, replacement, FOLLOWUP_PROMPTS[0])
        self.assertEqual(len(peer.observed), 1)

    def test_stop_is_separate_from_original_local_terminal(self):
        d, view, peer = self.setup_trial([packet("partial"), packet(" more", done=True)])
        for _ in range(4):
            d.advance()
        self.assertEqual(d.request_stop(view), "STOP_LATCHED")
        stop = d.take(view)
        self.assertEqual((stop.status, stop.local_outcome, stop.provisional),
                         ("STOP_REQUESTED", "UNKNOWN_HOLD", True))
        self.finish(d)
        final = d.take(view)
        self.assertEqual((final.status, final.local_outcome, final.text),
                         ("UNKNOWN_HOLD", "ABORTED_LOCAL", ""))
        self.assertEqual(len(peer.observed), 1)
        self.assertEqual(d.request_stop(view), "STOP_UNAVAILABLE")

    def test_foreign_worker_cannot_advance_or_close(self):
        d, view, peer = self.setup_trial([packet("READY", done=True)])
        rejected = []

        def foreign():
            for action in (d.advance, d.close):
                try:
                    action()
                except DeliveryRefusal as exc:
                    rejected.append(str(exc))

        thread = threading.Thread(target=foreign)
        thread.start()
        thread.join(timeout=2)
        self.assertFalse(thread.is_alive())
        self.assertEqual(rejected, ["OWNER_ACTION_UNAVAILABLE"] * 2)
        self.assertEqual(peer.observed, [])
        self.finish(d)
        self.assertEqual(d.take(view).status, "LOCAL_COMMITTED")

    def test_recycled_numeric_identity_cannot_take_over_delivery(self):
        d, view, peer = self.setup_trial([packet("READY", done=True)])
        original = threading.current_thread()
        self.assertIs(d._owner_thread, original)
        with patch("first_light_delivery.threading.current_thread", return_value=object()):
            for action in (d.advance, d.close, d.owner_outcome, d.owner_commit_reference):
                with self.assertRaisesRegex(DeliveryRefusal, "OWNER_ACTION_UNAVAILABLE"):
                    action()
        self.assertEqual(peer.observed, [])
        self.finish(d)
        self.assertEqual(d.take(view).status, "LOCAL_COMMITTED")

    def child_commands(self, commands):
        result = subprocess.run(
            [sys.executable, str(Path(__file__).with_name("first_light_delivery_child.py"))],
            input="".join(json.dumps(c) + "\n" for c in commands),
            capture_output=True, text=True, timeout=15, check=True)
        self.assertEqual(result.stderr, "")
        return [json.loads(line) for line in result.stdout.splitlines()]

    def test_actual_child_control_snapshot_and_no_retarget(self):
        commands = [
            {"op": "OBSERVE", "epoch": 1, "visible": True},
            {"op": "SUBMIT", "epoch": 1, "prompt": "wrong"},
            {"op": "SUBMIT", "epoch": 1, "prompt": PROMPT},
            {"op": "TAKE", "epoch": 1},
            *[{"op": "STEP"} for _ in range(4)],
            {"op": "TAKE", "epoch": 1},
            {"op": "OBSERVE", "epoch": 2, "visible": False},
            {"op": "OBSERVE", "epoch": 3, "visible": True},
            {"op": "TAKE", "epoch": 1},
            {"op": "TAKE", "epoch": 3},
            {"op": "STOP", "epoch": 3},
            {"op": "STEP"}, {"op": "STEP"}, {"op": "OUTCOME"},
            {"op": "TAKE", "epoch": 3}, {"op": "CLOSE"},
        ]
        replies = self.child_commands(commands)
        self.assertEqual(len(replies), len(commands))
        self.assertFalse(replies[1]["ok"])
        self.assertEqual(replies[3]["snapshot"]["status"], "PREPARED")
        partial = replies[8]
        self.assertEqual(partial["epoch"], 1)
        self.assertEqual(partial["snapshot"]["text"], "RE")
        self.assertTrue(partial["snapshot"]["provisional"])
        self.assertFalse(partial["snapshot"]["native_admitted"])
        self.assertEqual(set(partial["snapshot"]),
                         {"sequence", "status", "text", "local_outcome",
                          "provisional", "native_admitted"})
        self.assertFalse(replies[11]["ok"])
        self.assertIsNone(replies[12]["snapshot"])
        self.assertEqual(replies[13]["ack"], "STOP_UNAVAILABLE")
        self.assertEqual(replies[16]["status"], "LOCAL_COMMITTED")
        self.assertIsNone(replies[17]["snapshot"])
        self.assertEqual(replies[18]["local_outcome"], "COMMITTED_LOCAL")

    def test_actual_child_contextual_stop_and_terminal(self):
        commands = [
            {"op": "OBSERVE", "epoch": 1, "visible": True},
            {"op": "SUBMIT", "epoch": 1, "prompt": PROMPT},
            *[{"op": "STEP"} for _ in range(4)],
            {"op": "STOP", "epoch": 1}, {"op": "TAKE", "epoch": 1},
            {"op": "STEP"}, {"op": "TAKE", "epoch": 1}, {"op": "CLOSE"},
        ]
        replies = self.child_commands(commands)
        self.assertEqual(replies[6]["ack"], "STOP_LATCHED")
        self.assertEqual(replies[7]["snapshot"]["status"], "STOP_REQUESTED")
        self.assertEqual(replies[9]["snapshot"]["status"], "UNKNOWN_HOLD")
        self.assertEqual(replies[9]["snapshot"]["local_outcome"], "ABORTED_LOCAL")
        self.assertEqual(replies[9]["snapshot"]["text"], "")
        self.assertEqual(replies[10]["local_outcome"], "ABORTED_LOCAL")

    def test_independent_control_stops_actual_blocked_b2_read(self):
        from first_light_delivery_child import OwnerWorker, Control, ControlRefusal
        from test_ollama_chat_transport import FakeOllama
        from ollama_chat_transport import stream_chat

        blocked = threading.Event()
        release = threading.Event()
        observed = []

        class Peer(FakeOllama):
            def do_POST(self):
                size = int(self.headers["Content-Length"])
                observed.append(json.loads(self.rfile.read(size)))
                try:
                    self.send_response(200)
                    self.send_header("Content-Type", "application/x-ndjson")
                    self.end_headers()
                    self.wfile.write(packet("partial"))
                    self.wfile.flush()
                    blocked.set()
                    release.wait(8)
                    self.wfile.write(packet(" later", done=True))
                    self.wfile.flush()
                except OSError:
                    pass

        server = ThreadingHTTPServer(("127.0.0.1", 0), Peer)
        peer_thread = threading.Thread(target=server.serve_forever, daemon=True)
        peer_thread.start()
        endpoint = "http://127.0.0.1:%d" % server.server_address[1]

        def transport(**kw):
            kw["endpoint"] = endpoint
            yield from stream_chat(**kw)

        owner = OwnerWorker(transport)
        control = Control(owner)
        try:
            control.command({"op": "OBSERVE", "epoch": 1, "visible": True})
            control.command({"op": "SUBMIT", "epoch": 1, "prompt": PROMPT})
            for _ in range(4):
                control.command({"op": "STEP"})
            self.assertTrue(blocked.wait(2))
            partial = control.command({"op": "TAKE", "epoch": 1})["snapshot"]
            self.assertEqual(partial["text"], "partial")
            # Observe the actual HTTPResponse read entry, rather than
            # mistaking a queued future for a blocked socket operation.
            import http.client
            entered = threading.Event()
            original_readline = http.client.HTTPResponse.readline

            def observed_readline(response, *args, **kwargs):
                entered.set()
                return original_readline(response, *args, **kwargs)

            with patch.object(http.client.HTTPResponse, "readline", observed_readline):
                control.command({"op": "STEP_BEGIN"})
                self.assertTrue(entered.wait(2))
                self.assertFalse(control.command({"op": "STEP_POLL"})["done"])
                for op in ("STEP", "STEP_BEGIN", "OUTCOME", "CLOSE"):
                    with self.assertRaises(ControlRefusal):
                        control.command({"op": op})
                self.assertEqual(control.command({"op": "STOP", "epoch": 1})["ack"],
                                 "STOP_LATCHED")
                # Peer has not released its response. Cancellation must
                # interrupt B2 independently of the outstanding read.
                owner.pending.result(timeout=3)
            self.assertFalse(release.is_set())
            self.assertTrue(control.command({"op": "STEP_POLL"})["done"])
            final = control.command({"op": "TAKE", "epoch": 1})["snapshot"]
            self.assertEqual((final["status"], final["local_outcome"], final["text"]),
                             ("UNKNOWN_HOLD", "ABORTED_LOCAL", ""))
            self.assertEqual(len(observed), 1)
            self.assertFalse(final["native_admitted"])
            self.assertEqual(control.command({"op": "CLOSE"})["local_outcome"],
                             "ABORTED_LOCAL")
        finally:
            release.set()
            owner.dispose()
            server.shutdown()
            server.server_close()
            peer_thread.join(timeout=2)

    def test_wrong_prompt_is_unknown_not_admission_or_retry(self):
        calls = []
        d = FirstLightDelivery(test_transport=lambda **kw: calls.append(kw))
        self.addCleanup(d.close)
        view = object()
        d.observe_view(view)
        d.submit(view, "other")
        s = d.take(view)
        self.assertEqual((s.status, s.text, s.native_admitted),
                         ("UNKNOWN_HOLD", "", False))
        self.assertEqual(calls, [])
        with self.assertRaisesRegex(DeliveryRefusal, "SUBMIT_UNAVAILABLE"):
            d.submit(view, PROMPT)


if __name__ == "__main__":
    unittest.main()
