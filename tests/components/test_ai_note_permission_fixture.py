"""Offline exact note permission and release rehearsal."""
from dataclasses import replace
from pathlib import Path
import sys
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))
from services.connections import ai_enrollment_fixture as E
from services.connections import ai_note_permission_fixture as P

B = E.Binding("claude", "fixture-client", "fixture-principal",
              "fixture-connection", "fixture-model", "fixture-session",
              "fixture-epoch", "fixture-attempt", "fixture-challenge")
S = P.Scope("n1", 1, ("id", "title", "revision", "body"),
            "fixture-audience", "fixture-read")


def bound(binding=B):
    return E.advance(E.begin(binding, 0, 1000), 10,
                     E.Event(binding, 1, "FIXTURE_PROOF_ACCEPTED"))


def issued(scope=S, attempt=None):
    return P.issue("fixture-grant", attempt or bound(), scope, 20, 200)


def staged(scope=S, attempt=None):
    a = attempt or bound()
    return P.acquire(P.reserve(issued(scope, a), a, scope, 30), a, 40)


class PermissionTests(unittest.TestCase):
    def test_exact_projection_and_one_use(self):
        a = bound()
        g = staged(attempt=a)
        self.assertEqual(g.state, "STAGED")
        spent, data = P.release(g, a, S, 50)
        self.assertEqual(spent.state, "SPENT")
        self.assertEqual(data, {"id": "n1", "title": "Synthetic lantern",
                                "revision": 1, "body": "This is only a synthetic fixture."})
        self.assertEqual(P.release(spent, a, S, 51), (spent, None))
        self.assertEqual(P.reserve(spent, a, S, 51), spent)
        self.assertEqual(P.revoke(spent), spent)

    def test_exact_field_projection(self):
        a = bound()
        scope = replace(S, fields=("id", "title"))
        g, data = P.release(staged(scope, a), a, scope, 50)
        self.assertEqual(g.state, "SPENT")
        self.assertEqual(data, {"id": "n1", "title": "Synthetic lantern"})
        g, data = P.release(staged(scope, a), a, S, 50)
        self.assertEqual(g.reason, "SCOPE_MISMATCH")
        self.assertIsNone(data)

    def test_scope_denial_both_boundaries(self):
        a = bound()
        for bad in (replace(S, note="n2"), replace(S, note="*"),
                    replace(S, revision=2), replace(S, revision=True),
                    replace(S, fields=("body",)), replace(S, fields=("id", "attachment")),
                    replace(S, fields=("id", "id")), replace(S, audience="fixture-other"),
                    replace(S, purpose="fixture-learn"), replace(S, operation="notes.write"),
                    replace(S, operation="notes.list"), {"note": "n1"}):
            with self.subTest(bad=bad):
                self.assertEqual(P.reserve(issued(attempt=a), a, bad, 30).reason,
                                 "SCOPE_MISMATCH")
                g, data = P.release(staged(attempt=a), a, bad, 50)
                self.assertEqual(g.reason, "SCOPE_MISMATCH")
                self.assertIsNone(data)

    def test_issue_constraints(self):
        a = bound()
        for scope in (replace(S, note="real-note"), replace(S, fields=()),
                      replace(S, audience="real-account"), replace(S, revision=False),
                      replace(S, purpose="fixture-share"), replace(S, operation="notes.delete")):
            with self.assertRaises(ValueError):
                issued(scope, a)
        for attempt, now, expires in ((E.begin(B, 0, 1000), 20, 200),
                                      (a, 20, 1001), (a, 20, 20), (a, True, 200),
                                      (a, 9, 200)):
            with self.assertRaises(ValueError):
                P.issue("fixture-grant", attempt, S, now, expires)
        with self.assertRaises(ValueError):
            P.issue("real-grant", a, S, 20, 200)

    def test_revocation_and_expiry_during_acquisition(self):
        a = bound()
        g = staged(attempt=a)
        revoked = P.revoke(g)
        self.assertEqual(P.release(revoked, a, S, 50), (revoked, None))
        expired, data = P.release(g, a, S, 200)
        self.assertEqual(expired.reason, "EXPIRED")
        self.assertIsNone(data)
        self.assertEqual(P.release(expired, a, S, 50), (expired, None))
        self.assertEqual(P.release(g, a, S, 39)[0].reason, "CLOCK_INVALID")
        reserved = P.reserve(issued(attempt=a), a, S, 30)
        self.assertEqual(P.acquire(P.revoke(reserved), a, 40).reason, "REVOKED")

    def test_session_binding_and_loss(self):
        a = bound()
        g = staged(attempt=a)
        for field in B.__dataclass_fields__:
            different = "gemini" if field == "provider" else "fixture-other"
            other = bound(replace(B, **{field: different}))
            closed, data = P.release(g, other, S, 50)
            self.assertEqual(closed.reason, "SESSION_INVALID")
            self.assertIsNone(data)
        for kind in ("HOST_LOST", "REVOKE", "SESSION_REPLACED"):
            lost = E.advance(a, 45, E.Event(B, 2, kind))
            self.assertEqual(P.release(g, lost, S, 50)[0].reason, "SESSION_INVALID")

    def test_owner_record_change_and_order(self):
        a = bound()
        g = staged(attempt=a)
        changed = {"id": "n1", "revision": 1, "title": "changed", "body": "changed"}
        with patch.object(P, "_record", return_value=changed):
            self.assertEqual(P.release(g, a, S, 50)[0].reason, "RECORD_CHANGED")
        with patch.object(P, "_record", return_value=None):
            self.assertEqual(P.release(g, a, S, 50)[0].reason, "RECORD_CHANGED")
        ready = issued(attempt=a)
        self.assertEqual(P.release(ready, a, S, 30)[0].reason, "TRANSITION_INVALID")
        self.assertEqual(P.acquire(ready, a, 30).reason, "TRANSITION_INVALID")
        reserved = P.reserve(ready, a, S, 30)
        self.assertEqual(P.reserve(reserved, a, S, 31).reason, "REPLAY")

    def test_no_real_authority_or_io(self):
        a = bound()
        with patch("builtins.open", side_effect=AssertionError("file")), \
             patch("os.open", side_effect=AssertionError("file")), \
             patch("socket.socket", side_effect=AssertionError("network")), \
             patch("subprocess.Popen", side_effect=AssertionError("process")):
            g, data = P.release(staged(attempt=a), a, S, 50)
            view = P.display(g)
            self.assertTrue(view["simulated"])
            for name in ("liveAuthenticated", "grantsEnabled", "externalReleaseEnabled"):
                self.assertIs(view[name], False)
            self.assertEqual(view["access"], "HOLD")
            self.assertNotIn("fixture-", str(view))
            self.assertFalse(P.decision(g, {"allowed": True})["allowed"])
            self.assertEqual(data["id"], "n1")


if __name__ == "__main__":
    unittest.main(verbosity=2)
