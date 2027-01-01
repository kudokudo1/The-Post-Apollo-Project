"""Real Identity RS256 host + detached distinct Ed25519 reference roles.

All keys and phone data fictional. No installed root, service, grant or Send.
"""
from dataclasses import replace
import hashlib
import json
import unittest

from test_phone_connections_signed_preparation import Tests as IdentityFixture, ORIGINAL, PROFILE
from PhoneC5ReviewEvidence import (AUDIENCE, ENROLLMENT, ROLE_RECORD, ROLES, ReviewContext,
    PhoneC5Hold, prepare_review, verify_reference_evidence, canonical)
from PhoneNotificationBinding import SCHEMA as BINDING_SCHEMA, parse_binding
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey
from cryptography.hazmat.primitives.serialization import Encoding, PublicFormat


class TestPhoneC5(IdentityFixture):
    def context(self):
        return ReviewContext(enrollment_ref="1"*32,grant_ref="fixture-grant",grant_generation=2,
            revocation_generation=4,history_epoch="2"*32,previous_head="a"*64,previous_sequence=8,
            challenge="b"*64,host_id="fixture-protected-host",host_release_sha256="c"*64,
            provider_release_sha256="d"*64,peer_pid=12345,peer_uid=1000,peer_start_ticks=10,
            seat_ref="fixture-seat",issued_at=self.now,expires_at=self.now+90)

    def setup_social(self):
        self.assertEqual(self.callback(),{"status":"SIGNED_IN"})
        prepared=self.connector.prepare(ORIGINAL)
        return prepare_review(self.connector,prepared,ORIGINAL,context=self.context(),now=self.now)

    def signed_proof(self,review,**changes):
        intent=json.loads(review.wire)
        root=Ed25519PrivateKey.generate()
        keys={name:Ed25519PrivateKey.generate() for name in ROLES}
        def pub(key):return key.public_key().public_bytes(Encoding.Raw,PublicFormat.Raw)
        enrolled={k:intent[k] for k in ("enrollmentRef","principal","profile","routeSha256","hostId",
              "hostReleaseSha256","providerReleaseSha256","historyEpoch","revocationGeneration")}
        enrolled.update(schema=ENROLLMENT,audience=AUDIENCE,minimumSequence=8,consumers=[intent["consumer"]],
                        rolePublicKeys={name:pub(key).hex() for name,key in keys.items()},expiresAt=self.now+120)
        base={k:intent[k] for k in ("consumer","operationId","grantRef","grantGeneration","revocationGeneration","challenge")}
        base.update(schema=ROLE_RECORD,audience=AUDIENCE,intentSha256=hashlib.sha256(review.wire).hexdigest())
        records={
            "requester":dict(base,role=ROLES["requester"],decision="ORIGINAL_REVIEW_REQUESTED"),
            "reviewer":dict(base,role=ROLES["reviewer"],decision="EXACT_ORIGINAL_APPROVED"),
            "custody-spend":dict(base,role=ROLES["custody-spend"],decision="SPENT",
                historyEpoch=intent["historyEpoch"],previousHeadSha256=intent["previousHeadSha256"],
                previousSequence=intent["previousSequence"],headSha256="e"*64,sequence=9),
            "current-history":dict(base,role=ROLES["current-history"],decision="CURRENT",
                historyEpoch=intent["historyEpoch"],headSha256="e"*64,sequence=9,
                queryChallenge="f"*64,originalState="SPENT_ORIGINAL"),
        }
        # Mutations remain correctly signed to exercise semantic binding,
        # not merely signature failures.
        enrolled.update(changes.get("enrollment",{}))
        for role,doc in records.items():doc.update(changes.get(role,{}))
        if changes.get("alias_keys"):
            keys["reviewer"]=keys["requester"]
            enrolled["rolePublicKeys"]["reviewer"]=pub(keys["reviewer"]).hex()
        wire=canonical(enrolled)
        values=dict(enrollment_wire=wire,enrollment_signature=root.sign(ENROLLMENT.encode()+b"\0"+wire),
              reference_root_public=pub(root),expected_enrollment_ref=intent["enrollmentRef"],
              readback_challenge="f"*64,now=self.now)
        for role,prefix in (("requester","requester"),("reviewer","reviewer"),
                            ("custody-spend","spend"),("current-history","history")):
            wire=canonical(records[role]);values[prefix+"_wire"]=wire
            values[prefix+"_signature"]=keys[role].sign(ROLES[role].encode()+b"\0"+wire)
        return values

    def test_exact_review_actual_identity_and_valid_reference_roles_never_authorize(self):
        review=self.setup_social()
        display=review.display_for_authenticated_reviewer()
        self.assertEqual(display["recipient"],ORIGINAL.recipient);self.assertEqual(display["body"],ORIGINAL.body)
        self.assertNotIn(ORIGINAL.recipient.encode(),review.wire)
        self.assertNotIn(ORIGINAL.body.encode(),review.wire)
        state=verify_reference_evidence(review,**self.signed_proof(review))
        self.assertEqual(state["state"],"SIGNED_PHONE_SCOPE_REFERENCE_ONLY_HOLD")
        for flag in ("productionAuthority","canSend","operatorEnrolledRootVerified",
                     "independentCurrentHistoryVerified","independentHumanConsentVerified","durableOriginalSpendVerified"):
            self.assertFalse(state[flag])
        self.seat=False
        with self.assertRaises(PhoneC5Hold):
            prepare_review(self.connector,review.prepared,ORIGINAL,context=self.context(),now=self.now)

    def test_signed_scope_generation_head_and_role_substitutions_refused(self):
        review=self.setup_social()
        for change in (
            {"reviewer":{"consumer":"notifications-phone"}},
            {"reviewer":{"decision":"DENIED"}},
            {"reviewer":{"grantGeneration":3}},
            {"custody-spend":{"operationId":"other-original-001"}},
            {"custody-spend":{"sequence":8}},
            {"custody-spend":{"previousHeadSha256":"0"*64}},
            {"current-history":{"sequence":8}},
            {"current-history":{"headSha256":"0"*64}},
            {"current-history":{"queryChallenge":"b"*64}},
            {"current-history":{"originalState":"UNKNOWN"}},
            {"enrollment":{"revocationGeneration":5}},
            {"enrollment":{"consumers":["notifications-phone"]}},
            {"enrollment":{"minimumSequence":9}},
            {"enrollment":{"principal":"other"}},
            {"alias_keys":True},
        ):
            with self.subTest(change=change),self.assertRaises(PhoneC5Hold):
                verify_reference_evidence(review,**self.signed_proof(review,**change))
        proof=self.signed_proof(review)
        for changed in (
            dict(reference_root_public=Ed25519PrivateKey.generate().public_key().public_bytes(Encoding.Raw,PublicFormat.Raw)),
            dict(reviewer_signature=bytes(64)),
            dict(readback_challenge="b"*64),
            dict(now=self.now+91),
        ):
            with self.assertRaises(PhoneC5Hold):verify_reference_evidence(review,**dict(proof,**changed))
        with self.assertRaises(PhoneC5Hold):
            verify_reference_evidence(replace(review,original=replace(ORIGINAL,body="edited")),**proof)

    def test_notifications_consumers_card_and_fresh_recheck_required(self):
        self.assertEqual(self.callback(),{"status":"SIGNED_IN"})
        def binding(challenge):
            token="9"*64
            return parse_binding(json.dumps(dict(schema=BINDING_SCHEMA,notificationId=42,token=token,
                challenge=challenge,profile=PROFILE,incomingHandle="fixture-handle")),
                notification_id=42,token=token,challenge=challenge,profile=PROFILE,
                provider_owner=self.route.provider_owner,server_owner=":1.8")
        before=binding("5"*64);fresh=binding("6"*64)
        rows=[dict(key="fixture-thread",name="fictional",is_group=False,reply_ready=True,
                   unread=True,messages_truncated=False,recipients=[ORIGINAL.recipient],
                   messages=[dict(handle="fixture-handle",body="fictional",
                      timestamp="2026-01-01T12:00:00+00:00",outgoing=False,read=False)])]
        prepared,original=self.connector.prepare_notification(before,rows=rows,
            operation_id=ORIGINAL.operation_id,body=ORIGINAL.body)
        with self.assertRaises(PhoneC5Hold):
            prepare_review(self.connector,prepared,original,context=self.context(),now=self.now,
                binding=before,rows=rows)
        review=prepare_review(self.connector,prepared,original,context=self.context(),now=self.now,
                             binding=fresh,rows=rows)
        value=json.loads(review.wire)
        self.assertEqual(value["consumer"],"notifications-phone")
        self.assertEqual(value["notificationChallenge"],before.challenge)
        self.assertNotIn(before.incoming_handle.encode(),review.wire)
        result=verify_reference_evidence(review,**self.signed_proof(review))
        self.assertFalse(result["canSend"])
        with self.assertRaises(PhoneC5Hold):
            verify_reference_evidence(review,**self.signed_proof(review,reviewer={"consumer":"social-phone"}))
        rows[0]["recipients"]=["other@example.invalid"]
        with self.assertRaises(PhoneC5Hold):
            prepare_review(self.connector,prepared,original,context=self.context(),now=self.now,
                binding=fresh,rows=rows)

if __name__=="__main__": unittest.main()
