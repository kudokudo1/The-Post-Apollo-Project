"""Offline lifecycle tests; no real identity verification."""
import importlib.util
from dataclasses import replace
from pathlib import Path
import unittest
from unittest.mock import patch

SOURCE = Path(__file__).resolve().parents[2] / "services/connections/ai_enrollment_fixture.py"
SPEC = importlib.util.spec_from_file_location("enrollment", SOURCE)
F = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(F)

B = F.Binding("claude", "fixture-client", "fixture-principal",
              "fixture-connection", "fixture-model", "fixture-session",
              "fixture-epoch", "fixture-attempt", "fixture-challenge")


def start(binding=B):
    return F.begin(binding, 100, 200)


def event(kind="FIXTURE_PROOF_ACCEPTED", sequence=1, binding=B):
    return F.Event(binding, sequence, kind)


class Lifecycle(unittest.TestCase):
    def test_declared_is_not_authenticated(self):
        a = start()
        self.assertEqual(a.state, "WAITING")
        self.assertFalse(F.display(a)["liveAuthenticated"])
        self.assertEqual(F.decision(a, {}), {"allowed": False, "status": "REFUSED"})
        for b in (replace(B, principal="real-user"), replace(B, provider="other"),
                  replace(B, session=None), {}):
            with self.assertRaises(ValueError):
                start(b)
        for now, end in ((True, 200), (100, 100), (100, 99), (0, 300001)):
            with self.assertRaises(ValueError):
                F.begin(B, now, end)

    def test_simulated_binding_and_observation(self):
        a = F.advance(start(), 110, event())
        self.assertEqual(a.state, "SIMULATED_BOUND")
        self.assertEqual(F.advance(a, 120, event("FIXTURE_OBSERVED", 2)).sequence, 2)
        view = F.display(a)
        self.assertEqual(view["access"], "HOLD")
        self.assertTrue(view["simulated"])
        for key in ("liveAuthenticated", "enrollmentEnabled", "grantsEnabled"):
            self.assertIs(view[key], False)
        self.assertNotIn("fixture-", str(view))
        view["grantsEnabled"] = True
        self.assertFalse(F.display(a)["grantsEnabled"])

    def test_all_binding_dimensions(self):
        for field in B.__dataclass_fields__:
            value = "gemini" if field == "provider" else "fixture-other"
            other = replace(B, **{field: value})
            with self.subTest(field=field):
                a = F.advance(start(), 110, event(binding=other))
                self.assertEqual(a.reason, "BINDING_MISMATCH")
                self.assertEqual(a.state, "CLOSED")
                self.assertEqual(F.advance(a, 120, event()), a)

    def test_sequence_and_replay(self):
        a = F.advance(start(), 110, event())
        for seq in (0, 1, 3, True, 1.0):
            self.assertEqual(F.advance(a, 120, event("FIXTURE_OBSERVED", seq)).reason,
                             "SEQUENCE_INVALID")
        self.assertEqual(F.advance(a, 120, event(sequence=2)).reason,
                         "TRANSITION_INVALID")

    def test_terminal_events_stay_closed(self):
        a = F.advance(start(), 110, event())
        for kind in ("REVOKE", "HOST_LOST", "SESSION_REPLACED", "DENY"):
            closed = F.advance(a, 120, event(kind, 2))
            self.assertEqual(closed.reason, kind)
            self.assertEqual(F.advance(closed, 130, event(sequence=3)), closed)
            self.assertFalse(F.decision(closed, {"grant": True})["allowed"])
        self.assertEqual(F.advance(start(), 110, event("FIXTURE_OBSERVED")).reason,
                         "TRANSITION_INVALID")

    def test_expiry_and_clock_regression(self):
        a = F.advance(start(), 110, event())
        self.assertEqual(F.advance(a, 199).state, "SIMULATED_BOUND")
        self.assertEqual(F.advance(a, 200, event("FIXTURE_OBSERVED", 2)).reason, "EXPIRED")
        self.assertEqual(F.advance(a, 109).reason, "CLOCK_INVALID")
        self.assertEqual(F.advance(a, True).reason, "CLOCK_INVALID")
        self.assertEqual(F.advance(F.advance(a, 200), 120), F.advance(a, 200))

    def test_independent_attempts_and_no_positive_decision(self):
        other = replace(B, connection="fixture-other-connection",
                        session="fixture-other-session", attempt="fixture-other-attempt",
                        challenge="fixture-other-challenge")
        a = F.advance(start(), 110, event())
        b = F.advance(start(other), 110, event(binding=other))
        a = F.advance(a, 120, event("REVOKE", 2))
        self.assertEqual(a.state, "CLOSED")
        self.assertEqual(b.state, "SIMULATED_BOUND")
        for state in (a, b, start(), None, {"authenticated": True}):
            self.assertEqual(F.decision(state, {"allowed": True}),
                             {"allowed": False, "status": "REFUSED"})

    def test_no_application_io(self):
        with patch("builtins.open", side_effect=AssertionError("file")), \
             patch("os.open", side_effect=AssertionError("file")), \
             patch("socket.socket", side_effect=AssertionError("network")), \
             patch("subprocess.Popen", side_effect=AssertionError("process")):
            a = F.advance(start(), 110, event())
            self.assertFalse(F.display(a)["liveAuthenticated"])
            self.assertFalse(F.decision(a, {})["allowed"])


if __name__ == "__main__":
    unittest.main(verbosity=2)
