"""III.5c joins the actual UI review policy to existing synthetic fixtures.

No runtime adapter, real Claude session, owner invocation or disclosure.
"""
from dataclasses import replace
import json
from pathlib import Path
import subprocess
import sys
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))
from services.connections import ai_capability_catalog as C
from services.connections import ai_enrollment_fixture as E
from services.connections import ai_note_permission_fixture as P

GENERATOR = ROOT / "tests/components/fixtures/ai_permission_review_vectors.cjs"
B = E.Binding("claude", "fixture-client", "fixture-principal",
              "fixture-connection", "fixture-model", "fixture-session",
              "fixture-epoch", "fixture-attempt", "fixture-challenge")
RECORD = {"id": "n1", "title": "Synthetic lantern", "revision": 1,
          "body": "This is only a synthetic fixture."}
FIELDS = ("id", "title", "revision", "body")
FIXED_REVIEW = {
    "simulated": True, "recipient": "CLAUDE CODE // UNVERIFIED",
    "audience": "fixture-audience", "purpose": "fixture-read",
    "note": "n1", "title": "Synthetic lantern", "revision": 1,
    "operation": "notes.read", "uses": 1, "grantsEnabled": False,
    "externalReleaseEnabled": False,
}


def scope_from_review(review):
    """Strict test-only conversion, never an authorization or runtime API."""
    if type(review) is not dict or set(review) != set(FIXED_REVIEW) | {"fields", "seconds"}:
        raise ValueError("INVALID_REVIEW")
    if any(type(review[k]) is not type(v) or review[k] != v
           for k, v in FIXED_REVIEW.items()):
        raise ValueError("INVALID_REVIEW")
    fields = review["fields"]
    if (type(fields) is not list or not fields
            or any(type(f) is not str or f not in FIELDS for f in fields)
            or fields != [f for f in FIELDS if f in fields]):
        raise ValueError("INVALID_FIELDS")
    seconds = review["seconds"]
    if type(seconds) is not int or seconds not in (30, 60, 120):
        raise ValueError("INVALID_DURATION")
    return P.Scope(review["note"], review["revision"], tuple(fields),
                   review["audience"], review["purpose"], review["operation"]), seconds


def bound(binding=B):
    return E.advance(E.begin(binding, 0, 200_000), 10,
                     E.Event(binding, 1, "FIXTURE_PROOF_ACCEPTED"))


def staged(review):
    scope, seconds = scope_from_review(review)
    attempt = bound()
    grant = P.issue("fixture-grant", attempt, scope, 20, 20 + seconds * 1000)
    grant = P.reserve(grant, attempt, scope, 30)
    grant = P.acquire(grant, attempt, 40)
    return attempt, scope, grant


class JoinedRehearsal(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        result = subprocess.run(["node", str(GENERATOR)], cwd=ROOT,
                                capture_output=True, text=True, check=True, timeout=15)
        cls.payload = json.loads(result.stdout)
        cls.vectors = cls.payload["vectors"]

    def test_review_matrix(self):
        self.assertIsNone(self.payload["empty"])
        self.assertIsNone(self.payload["noFields"])
        expected = {(seconds, mask) for seconds in (30, 60, 120)
                    for mask in range(1, 16)}
        self.assertEqual(len(self.vectors), 45)
        self.assertEqual({(v["seconds"], v["mask"]) for v in self.vectors}, expected)
        self.assertEqual(P.FIELDS, FIELDS)
        for v in self.vectors:
            with self.subTest(seconds=v["seconds"], mask=v["mask"]):
                scope, seconds = scope_from_review(v["review"])
                self.assertEqual(seconds, v["seconds"])
                self.assertEqual(scope.fields, tuple(f for i, f in enumerate(FIELDS)
                                                   if v["mask"] & (1 << i)))
                attempt, scope, grant = staged(v["review"])
                self.assertEqual(grant.state, "STAGED")
                self.assertEqual(grant.expires, 20 + seconds * 1000)
                spent, data = P.release(grant, attempt, scope, 50)
                self.assertEqual(spent.state, "SPENT")
                self.assertEqual(data, {f: RECORD[f] for f in scope.fields})
                self.assertEqual(P.release(spent, attempt, scope, 51), (spent, None))
                self.assertEqual(P.reserve(spent, attempt, scope, 51), spent)
                self.assertFalse(P.display(spent)["externalReleaseEnabled"])
                self.assertFalse(P.decision(spent, {"allowed": True})["allowed"])

    def test_revoke_expire_and_session_loss(self):
        for v in self.vectors:
            a, s, g = staged(v["review"])
            revoked = P.revoke(g)
            self.assertEqual(P.release(revoked, a, s, 50), (revoked, None))
            closed, data = P.release(g, a, s, g.expires)
            self.assertEqual((closed.reason, data), ("EXPIRED", None))
            lost = E.advance(a, 45, E.Event(B, 2, "HOST_LOST"))
            closed, data = P.release(g, lost, s, 50)
            self.assertEqual((closed.reason, data), ("SESSION_INVALID", None))
            other = bound(replace(B, session="fixture-other-session"))
            closed, data = P.release(g, other, s, 50)
            self.assertEqual((closed.reason, data), ("SESSION_INVALID", None))

    def test_scope_substitution(self):
        for v in self.vectors:
            a, s, g = staged(v["review"])
            for bad in (replace(s, note="n2"), replace(s, revision=2),
                        replace(s, audience="fixture-other"), replace(s, operation="notes.write"),
                        replace(s, purpose="fixture-share"), replace(s, fields=("attachment",))):
                closed, data = P.release(g, a, bad, 50)
                self.assertEqual((closed.reason, data), ("SCOPE_MISMATCH", None))

    def test_review_not_authority(self):
        review = self.vectors[-1]["review"]
        for bad in (None, {}, {**review, "grant": True},
                    {**review, "grantsEnabled": True},
                    {**review, "externalReleaseEnabled": True},
                    {**review, "simulated": False},
                    {**review, "note": "n2"}, {**review, "revision": True},
                    {**review, "seconds": 121}, {**review, "seconds": "120"},
                    {**review, "fields": []}, {**review, "fields": ["id", "id"]},
                    {**review, "fields": ["body", "id"]}):
            with self.subTest(bad=bad):
                with self.assertRaises(ValueError):
                    scope_from_review(bad)
        # The real candidate gate still refuses even a syntactically valid request.
        wire = json.dumps({"contract": C.CONTRACT, "capability": "notes.read",
                           "arguments": {"note": "n1", "revision": 1}}).encode()
        self.assertEqual(C.inspect_request(wire), "VALID_SHAPE")
        self.assertEqual(C.decide(wire), {"contract": C.CONTRACT, "allowed": False,
                                         "status": "REFUSED"})
        self.assertFalse(E.decision(bound(), review)["allowed"])


    def test_saved_release_intent_matrix(self):
        vectors = self.payload["savedIntents"]
        self.assertEqual(len(vectors),45)
        digests=set()
        for v in vectors:
            intent=v["intent"]
            self.assertEqual(intent["arguments"],{"note":"n7","revision":4})
            self.assertEqual(intent["fields"],[f for i,f in enumerate(FIELDS) if v["mask"] & (1<<i)])
            self.assertEqual(intent["seconds"],v["seconds"])
            self.assertNotIn("LOCAL PRIVATE TITLE",json.dumps(intent))
            result=C.inspect_note_release_intent(json.dumps(intent).encode())
            self.assertIsNotNone(result)
            self.assertFalse(result["allowed"])
            self.assertEqual(result["status"],"RECIPIENT_AND_CONSENT_UNVERIFIED_HOLD")
            digests.add(result["intentDigest"])
            self.assertEqual(result,C.inspect_note_release_intent(
                json.dumps(intent,sort_keys=True,separators=(",",":")).encode()))
            self.assertFalse(C.decide(json.dumps(intent).encode())["allowed"])
        self.assertEqual(len(digests),45)

    def test_saved_intent_substitution_and_no_authority(self):
        valid=self.payload["savedIntents"][-1]["intent"]
        original=C.inspect_note_release_intent(json.dumps(valid).encode())
        for key,value in (("sourceHash","b"*64),("seconds",30),
                          ("fields",["body"]),("arguments",{"note":"n8","revision":4}),
                          ("arguments",{"note":"n7","revision":5})):
            changed=C.inspect_note_release_intent(json.dumps({**valid,key:value}).encode())
            self.assertIsNotNone(changed)
            self.assertFalse(changed["allowed"])
            self.assertNotEqual(original["intentDigest"],changed["intentDigest"])
        for bad in (None,{}, {**valid,"grant":True},{**valid,"principal":"claimed"},
                    {**valid,"audience":"verified"}, {**valid,"uses":True},
                    {**valid,"seconds":120.0},{**valid,"fields":["id","id"]},
                    {**valid,"fields":["body","id"]},{**valid,"fields":["attachment"]},
                    {**valid,"sourceHash":"ABSENT"},{**valid,"requestedAdapter":"other"},
                    {**valid,"arguments":{"note":"n7","revision":True}}):
            self.assertIsNone(C.inspect_note_release_intent(json.dumps(bad).encode()))
        raw=json.dumps(valid).encode()
        self.assertIsNone(C.inspect_note_release_intent(raw[:-1]+b',"uses":1}'))
        self.assertIsNone(C.inspect_note_release_intent(b" "*4097))
        self.assertIsNone(C.inspect_note_release_intent(b"["*100+b"]"*100))


if __name__ == "__main__":
    unittest.main(verbosity=2)
