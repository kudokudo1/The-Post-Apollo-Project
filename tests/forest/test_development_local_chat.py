"""C1 real B2 loopback transport via existing Runtime worker, no model."""
import sys
import threading
import time
import unittest
from pathlib import Path
from unittest.mock import patch
from http.server import ThreadingHTTPServer

sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"scripts/forest"))
from real_local_runtime_stdio import Worker, Refusal
from test_ollama_chat_transport import FakeOllama, packet


class DevelopmentChatTests(unittest.TestCase):
    def setUp(self):
        FakeOllama.observed = []
        FakeOllama.lines = [packet("Hello"),packet(" Cherry",done=True)]
        self.server = ThreadingHTTPServer(("127.0.0.1",0),FakeOllama)
        self.thread = threading.Thread(target=self.server.serve_forever,daemon=True)
        self.thread.start()
        self.endpoint = "http://127.0.0.1:%d" % self.server.server_address[1]
        self.patch = patch("development_local_chat.ENDPOINT",self.endpoint)
        self.patch.start()
        self.worker = Worker(owner_lifetime_deadline_ns=time.monotonic_ns()+30_000_000_000,
                             development=True)

    def tearDown(self):
        try:
            self.worker.dispose()
        finally:
            self.patch.stop()
            self.server.shutdown()
            self.server.server_close()
            self.thread.join(2)

    def command(self,op,**data):
        return self.worker.command(op,data)

    def begin(self):
        self.assertEqual(self.command("HELLO")["admission"],"DEVELOPMENT_LOCAL")
        self.assertTrue(self.command("OBSERVE",epoch=1))
        self.assertEqual(self.command("SUBMIT_BEGIN",epoch=1,model="Cherry:Tree",
                                      prompt="A real arbitrary text prompt"),"PENDING")
        self.worker.pending.result(timeout=5)
        accepted=self.command("SUBMIT_POLL")
        self.assertTrue(accepted["accepted"])
        self.assertEqual(FakeOllama.observed,[])
        self.assertEqual(self.command("STEP_BEGIN"),"REFUSED")
        self.assertTrue(self.command("ATTACH",correlation=accepted["correlation"]))
        return accepted["correlation"]

    def step(self,c):
        self.assertEqual(self.command("STEP_BEGIN"),"PENDING")
        self.worker.pending.result(timeout=5)
        self.assertEqual(self.command("STEP_POLL"),"DONE")
        return self.command("TAKE",correlation=c)["snapshot"]

    def complete(self, correlation, max_steps=128):
        snapshots = []
        for _ in range(max_steps):
            snapshots.append(self.step(correlation))
            if snapshots[-1]["status"] in ("DEVELOPMENT_COMPLETE", "DEVELOPMENT_FAILED"):
                return snapshots
        self.fail("Original turn did not terminate within step budget")

    def test_real_transport_only_after_attach_and_explicit_ephemeral_completion(self):
        c=self.begin()
        snapshots=self.complete(c)
        self.assertEqual(snapshots[0]["status"], "DEVELOPMENT_GENERATING")
        self.assertEqual(snapshots[1]["text"], "Hello")
        self.assertTrue(snapshots[1]["provisional"])
        self.assertEqual(snapshots[-1]["status"], "DEVELOPMENT_COMPLETE")
        self.assertEqual(snapshots[-1]["text"],"Hello Cherry")
        self.assertFalse(any(s["native_admitted"] for s in snapshots))
        self.assertEqual(snapshots[-1]["local_outcome"],"DEVELOPMENT_EPHEMERAL")
        self.assertFalse(snapshots[-1]["provisional"])
        self.assertEqual(len(FakeOllama.observed),1)
        method,path,body=FakeOllama.observed[0]
        self.assertEqual((method,path),("POST","/api/chat"))
        self.assertEqual(body["model"],"Cherry:Tree")
        self.assertEqual(body["messages"],[{"role":"user","content":"A real arbitrary text prompt"}])
        self.assertEqual(self.command("CLOSE"),"DEVELOPMENT_EPHEMERAL")

    def test_fragmented_response_preserves_exact_text_under_step_budget(self):
        fragments = ["é" if n % 7 else "x" for n in range(400)]
        FakeOllama.lines = [packet(fragment) for fragment in fragments] + [packet("", done=True)]
        c = self.begin()
        snapshots = self.complete(c, max_steps=20)
        self.assertEqual(snapshots[1]["text"], fragments[0])
        self.assertTrue(snapshots[1]["provisional"])
        for earlier, later in zip(snapshots, snapshots[1:]):
            self.assertTrue(later["text"].startswith(earlier["text"]))
        self.assertEqual(snapshots[-1]["status"], "DEVELOPMENT_COMPLETE")
        self.assertEqual(snapshots[-1]["text"], "".join(fragments))
        self.assertEqual(len(FakeOllama.observed), 1)
        self.assertEqual(self.command("CLOSE"), "DEVELOPMENT_EPHEMERAL")

    def test_stop_interrupts_blocked_read_inside_batch(self):
        stalled = threading.Event()
        release = threading.Event()
        def slow_stream():
            yield packet("first")
            yield packet("second")
            stalled.set()
            release.wait(5)
            yield packet("forbidden-after-stop", done=True)
        FakeOllama.lines = slow_stream()
        c = self.begin()
        try:
            self.assertEqual(self.step(c)["text"], "")
            self.assertEqual(self.step(c)["text"], "first")
            self.assertEqual(self.command("STEP_BEGIN"), "PENDING")
            self.assertTrue(stalled.wait(2))
            self.assertTrue(self.command("STOP", correlation=c))
            self.worker.pending.result(timeout=2)
            self.assertEqual(self.command("STEP_POLL"), "DONE")
            snapshot = self.command("TAKE", correlation=c)["snapshot"]
            self.assertEqual(snapshot["status"], "DEVELOPMENT_FAILED")
            self.assertEqual(snapshot["reason"], "OLLAMA_CANCELLED")
            self.assertEqual(snapshot["text"], "")
            self.assertEqual(len(FakeOllama.observed), 1)
            self.assertEqual(self.command("CLOSE"), "UNKNOWN_HOLD")
        finally:
            release.set()

    def test_stop_before_dispatch_does_not_call_ollama(self):
        c=self.begin()
        self.assertTrue(self.command("STOP",correlation=c))
        snapshot=self.step(c)
        self.assertEqual(snapshot["status"],"DEVELOPMENT_FAILED")
        self.assertEqual(snapshot["reason"],"OLLAMA_CANCELLED")
        self.assertEqual(FakeOllama.observed,[])
        self.assertEqual(self.command("CLOSE"),"UNKNOWN_HOLD")

    def test_next_turn_rejects_stale_operations_and_stop_does_not_dispatch(self):
        c = self.begin()
        self.assertFalse(self.command("OBSERVE", epoch=2))
        self.assertEqual(self.complete(c)[-1]["status"],
                         "DEVELOPMENT_COMPLETE")
        self.assertTrue(self.command("OBSERVE", epoch=2))
        self.assertIsNone(self.command("TAKE", correlation=c))
        self.assertFalse(self.command("STOP", correlation=c))
        self.assertFalse(self.command("OBSERVE", epoch=3))
        self.assertEqual(self.command("SUBMIT_BEGIN", epoch=2, model="Cherry:Tree",
                                      prompt="Follow up"), "PENDING")
        self.worker.pending.result(timeout=5)
        followup = self.command("SUBMIT_POLL")["correlation"]
        self.assertNotEqual(c, followup)
        self.assertFalse(self.command("ATTACH", correlation=c))
        self.assertTrue(self.command("ATTACH", correlation=followup))
        self.assertTrue(self.command("STOP", correlation=followup))
        self.assertEqual(self.step(followup)["reason"], "OLLAMA_CANCELLED")
        self.assertEqual(len(FakeOllama.observed), 1)
        self.assertFalse(self.command("OBSERVE", epoch=3))

    def test_utf8_history_limit_preserves_existing_exchange_without_another_post(self):
        prompt, reply = "é" * 2048, "界" * 1365
        FakeOllama.lines = [packet(reply, done=True)]
        self.assertEqual(self.command("HELLO")["admission"], "DEVELOPMENT_LOCAL")
        for turn in (1, 2):
            self.assertTrue(self.command("OBSERVE", epoch=turn))
            self.assertEqual(self.command("SUBMIT_BEGIN", epoch=turn,
                                          model="Cherry:Tree", prompt=prompt), "PENDING")
            self.worker.pending.result(timeout=5)
            token = self.command("SUBMIT_POLL")["correlation"]
            self.assertTrue(self.command("ATTACH", correlation=token))
            for _ in range(3):
                snapshot = self.step(token)
            self.assertEqual(snapshot["status"], "DEVELOPMENT_COMPLETE")
            self.assertEqual(snapshot["text"], reply)
        self.assertFalse(self.command("OBSERVE", epoch=3))
        self.assertEqual(len(FakeOllama.observed), 2)
        self.assertEqual(FakeOllama.observed[-1][2]["messages"], [
            {"role": "user", "content": prompt}, {"role": "assistant", "content": reply},
            {"role": "user", "content": prompt}])
        self.assertEqual(self.command("CLOSE"), "DEVELOPMENT_EPHEMERAL")

    def test_provider_failure_is_reported_without_raw_body(self):
        FakeOllama.lines = [packet("", done=True)]
        c=self.begin()
        self.assertEqual(self.step(c)["status"],"DEVELOPMENT_GENERATING")
        snapshot=self.step(c)
        self.assertEqual(snapshot["status"],"DEVELOPMENT_FAILED")
        self.assertEqual(snapshot["reason"],"OLLAMA_EMPTY_RESPONSE")
        self.assertEqual(snapshot["text"],"")
        self.assertEqual(self.command("CLOSE"),"UNKNOWN_HOLD")

    def test_unsupported_model_refused_without_post(self):
        self.command("HELLO")
        self.command("OBSERVE",epoch=1)
        self.assertEqual(self.command("SUBMIT_BEGIN",epoch=1,model="other:latest",
                                      prompt="hello"),"PENDING")
        self.worker.pending.result(timeout=5)
        self.assertEqual(self.command("SUBMIT_POLL"),"REFUSED")
        self.assertEqual(FakeOllama.observed,[])
        self.assertEqual(self.command("CLOSE"),"UNKNOWN_HOLD")

    def test_development_does_not_enable_held_v2(self):
        with self.assertRaises(Refusal):
            self.command("HELLO",version=2)
        self.assertEqual(FakeOllama.observed,[])

    def test_closed_session_can_be_restarted_only_as_a_fresh_original(self):
        self.assertEqual(self.command("HELLO")["admission"], "DEVELOPMENT_LOCAL")
        history = []
        tokens = []
        for epoch in range(1, 5):
            prompt = "Prompt %d" % epoch
            self.assertTrue(self.command("OBSERVE", epoch=epoch))
            self.assertEqual(self.command("SUBMIT_BEGIN", epoch=epoch,
                                          model="Cherry:Tree", prompt=prompt), "PENDING")
            self.worker.pending.result(timeout=5)
            accepted = self.command("SUBMIT_POLL")
            self.assertTrue(accepted["accepted"])
            token = accepted["correlation"]
            self.assertNotIn(token, tokens)
            tokens.append(token)
            self.assertTrue(self.command("ATTACH", correlation=token))
            snapshots = self.complete(token)
            self.assertEqual(snapshots[-1]["status"], "DEVELOPMENT_COMPLETE")
            self.assertFalse(any(s["native_admitted"] for s in snapshots))
            history.append({"role": "user", "content": prompt})
            self.assertEqual(FakeOllama.observed[-1][2]["messages"], history)
            history.append({"role": "assistant", "content": "Hello Cherry"})
        self.assertFalse(self.command("OBSERVE", epoch=5))
        self.assertEqual(len(FakeOllama.observed), 4)
        self.assertEqual(self.command("CLOSE"), "DEVELOPMENT_EPHEMERAL")
        self.worker.dispose()

        # A fresh explicit DEV CHAT launch uses a new lifetime, not a retry.
        self.worker = Worker(owner_lifetime_deadline_ns=time.monotonic_ns()+30_000_000_000,
                             development=True)
        self.assertEqual(self.command("HELLO")["admission"], "DEVELOPMENT_LOCAL")
        self.assertTrue(self.command("OBSERVE", epoch=1))
        self.assertEqual(self.command("SUBMIT_BEGIN", epoch=1, model="Cherry:Tree",
                                      prompt="Fresh turn"), "PENDING")
        self.worker.pending.result(timeout=5)
        accepted = self.command("SUBMIT_POLL")
        self.assertTrue(accepted["accepted"])
        fresh = accepted["correlation"]
        self.assertNotIn(fresh, tokens)
        for old in tokens:
            self.assertFalse(self.command("ATTACH", correlation=old))
        self.assertEqual(len(FakeOllama.observed), 4)
        self.assertTrue(self.command("ATTACH", correlation=fresh))
        snapshots = self.complete(fresh)
        self.assertEqual(snapshots[-1]["status"], "DEVELOPMENT_COMPLETE")
        self.assertEqual(len(FakeOllama.observed), 5)
        self.assertEqual(FakeOllama.observed[-1][2]["messages"],
                         [{"role": "user", "content": "Fresh turn"}])
        self.assertFalse(any(s["native_admitted"] for s in snapshots))
        self.assertEqual(self.command("CLOSE"), "DEVELOPMENT_EPHEMERAL")


if __name__=="__main__":
    unittest.main()
