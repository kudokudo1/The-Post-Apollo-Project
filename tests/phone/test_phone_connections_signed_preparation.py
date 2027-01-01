"""Real existing RS256 verifier + host callback; only network transport mocked.

No socket, device, live identity, message, consent or production grant. The
full HTTPS/loopback witness is separately exercised by the existing Identity CI.
"""
import base64
import json
from dataclasses import replace
from pathlib import Path
import sys
import tempfile
import sqlite3
import unittest
from urllib.parse import urlencode, parse_qs, urlsplit
import jwt
from cryptography.hazmat.primitives.asymmetric import rsa

ROOT=Path(__file__).resolve().parents[2]
for p in ("services/identity","services/phone","services/connections/phone"):
    sys.path.insert(0,str(ROOT/p))
from desktop_host_lifecycle_v0 import DesktopHostLifecycle, HostLifecycleConfig
from durable_context_store_v0 import DurableContextStore
from desktop_session_host_v0 import DesktopSessionHost, TrustedHostConfig
from host_oidc_code_exchange_v0 import HostOidcCodeExchange, HostOidcExchangeConfig
from BlueFerryHostReplyPort import OriginalReply
from PhoneSendConnectionPreparation import PhoneSendConnectionPreparation
from PhoneNotificationBinding import parse_binding, same_live_binding, SCHEMA
from PhoneDefaultRouteObservation import (DEFAULT_ROUTE, PrivateDefaultRouteCandidate, observe_default_route, _candidate_device)

ISSUER="https://idp.fixture.invalid/realms/test"
AUTH=ISSUER+"/auth"
REDIRECT="http://127.0.0.1:8765/callback"
PROFILE="123e4567-e89b-42d3-a456-426614174000"
ORIGINAL=OriginalReply("fixture-original-001",PROFILE,DEFAULT_ROUTE,
    PROFILE+":fixture-thread","fixture@example.invalid","invented reply")

def b64int(x):
    return base64.urlsafe_b64encode(x.to_bytes((x.bit_length()+7)//8,"big")).rstrip(b"=").decode()

class Tests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.signer=rsa.generate_private_key(public_exponent=65537,key_size=2048)
        cls.other=rsa.generate_private_key(public_exponent=65537,key_size=2048)
        pub=cls.signer.public_key().public_numbers()
        cls.jwks={"keys":[dict(kid="fixture-rsa",kty="RSA",alg="RS256",use="sig",
                              n=b64int(pub.n),e=b64int(pub.e))]}
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory(); self.addCleanup(self.temp.cleanup)
        self.now=1800000000;self.seat=True;self.urls=[];self.mode="good"
        self.db=Path(self.temp.name)/"fixture-owner.sqlite3"
        with sqlite3.connect(self.db) as db:
            db.executescript((ROOT/"services/identity/durable_context_schema_v0.sql").read_text())
            db.execute("PRAGMA user_version=1")
            db.executemany("INSERT INTO principals VALUES (?)",[("canonical-fixture",),("canonical-other",)])
            db.execute("INSERT INTO provider_subjects VALUES (?,?,?)",(ISSUER,"fictional-subject","canonical-fixture"))
        self.owner=DurableContextStore(self.db)
        self.exchange=HostOidcCodeExchange(config=HostOidcExchangeConfig(
            issuer=ISSUER,token_endpoint=ISSUER+"/token",authorization_endpoint=AUTH,
            client_id="fixture-client"),trusted_jwks=self.jwks,clock=lambda:self.now)
        # Replace only the private HTTP response, retaining actual RS256/JWT,
        # issuer, audience, nonce, expiry validation and host callback code.
        def response(code,verifier,redirect):
            q=parse_qs(urlsplit(self.urls[-1]).query)
            claims=dict(iss=ISSUER,aud="fixture-client",sub="fictional-subject",
                iat=self.now,exp=self.now+120,nonce=q["nonce"][0])
            if self.mode=="wrong-nonce": claims["nonce"]="not-the-request-nonce"
            token=jwt.encode(claims,self.other if self.mode=="wrong-key" else self.signer,
                algorithm="RS256",headers={"kid":"fixture-rsa"})
            return dict(access_token="fictional-bearer",id_token=token,token_type="Bearer",expires_in=120)
        self.exchange._token_response=response
        self.host=DesktopHostLifecycle(config=HostLifecycleConfig(
            issuer=ISSUER,authorization_endpoint=AUTH,client_id="fixture-client",
            api_audience="fictional-api",runtime_directory=Path(self.temp.name)),
            browser_open=self.urls.append,exchange_and_verify=self.exchange.exchange_and_verify,
            api_get=lambda _:None,clock=lambda:self.now,session_is_active=lambda:self.seat,
            resolve_connection_principal=self.owner.resolve_principal)
        # Test-only in-process startup avoids forbidden Unix/network sockets.
        self.host._session=DesktopSessionHost(config=TrustedHostConfig(
            issuer=ISSUER,authorization_endpoint=AUTH,client_id="fixture-client",
            redirect_uri=REDIRECT,api_audience="fictional-api"),browser_open=self.urls.append,
            exchange_and_verify=self.exchange.exchange_and_verify,api_get=lambda _:None,
            clock=lambda:self.now,resolve_connection_principal=self.owner.resolve_principal)
        self.host._status="STARTED"
        self.addCleanup(self.host.close)
        self.route=PrivateDefaultRouteCandidate(PROFILE,":1.20",":1.2","/org/bluez/hci0/dev_fixture","00:11:22:33:44:55")
        self.connector=PhoneSendConnectionPreparation(self.host,observe_route=lambda profile:self.route)
    def callback(self):
        self.assertEqual(self.host.begin_login(),{"status":"LOGIN_PENDING"})
        q=parse_qs(urlsplit(self.urls[-1]).query)
        return self.host._accept_callback(REDIRECT+"?"+urlencode(
            dict(code="fictional-code",state=q["state"][0],iss=ISSUER)))
    def test_actual_signed_token_bound_exact_original_and_revocation(self):
        self.assertIsNone(self.connector.prepare(ORIGINAL))
        self.assertEqual(self.callback(),{"status":"SIGNED_IN"})
        p=self.connector.prepare(ORIGINAL)
        self.assertIsNotNone(p)
        self.assertEqual(p.identity.principal_ref,"canonical-fixture")
        self.assertTrue(self.connector.still_matches(p,ORIGINAL))
        for edit in (dict(body="different"),dict(recipient="other@example.invalid"),
                     dict(line="other-fixture-line"),dict(operation_id="other-original-id")):
            self.assertFalse(self.connector.still_matches(p,replace(ORIGINAL,**edit)))
        self.assertEqual(self.connector.status()["state"],"ENROLLED_DEFAULT_ROUTE_AND_SEND_CONSENT_REQUIRED")
        self.assertFalse(self.connector.status()["canSend"])
        self.assertFalse(self.connector.status()["routeEligible"])
        self.seat=False
        self.assertFalse(self.connector.still_matches(p,ORIGINAL))
        self.seat=True
        self.assertIsNone(self.connector.prepare(ORIGINAL))
    def test_notification_binding_exact_fresh_identity_and_separate_scope(self):
        def binding(challenge="a"*64, **edits):
            request=dict(notification_id=42,token="1"*64,challenge=challenge,profile=PROFILE,
                         provider_owner=self.route.provider_owner,server_owner=":1.8")
            value=dict(schema=SCHEMA,notificationId=42,token=request["token"],
                       challenge=challenge,profile=PROFILE,incomingHandle="fixture-native-handle")
            value.update(edits)
            return parse_binding(json.dumps(value),**request)
        rows=[dict(key="fixture-thread",name="identical display",is_group=False,reply_ready=True,
                   unread=True,messages_truncated=False,recipients=[ORIGINAL.recipient],
                   messages=[dict(handle="fixture-native-handle",body="fictional incoming",
                     timestamp="2026-01-01T12:00:00+00:00",outgoing=False,read=False)])]
        first=binding()
        self.assertIsNotNone(first)
        self.assertIsNone(binding(profile="wrong"))
        self.assertIsNone(binding(notificationId=True))
        self.assertIsNone(binding(incomingHandle="\x00bad"))
        self.assertIsNone(binding(unexpected="no"))
        self.assertIsNone(self.connector.prepare_notification(first,rows=rows,
            operation_id=ORIGINAL.operation_id,body=ORIGINAL.body))
        self.assertEqual(self.callback(),{"status":"SIGNED_IN"})
        prepared,original=self.connector.prepare_notification(first,rows=rows,
            operation_id=ORIGINAL.operation_id,body=ORIGINAL.body)
        self.assertEqual(original,ORIGINAL)
        self.assertEqual(prepared.consumer,"notifications-phone")
        self.assertFalse(self.connector.still_matches(prepared,original))
        self.assertFalse(self.connector.still_matches_notification(prepared,original,binding=first,rows=rows))
        fresh=binding("b"*64)
        self.assertTrue(same_live_binding(first,fresh))
        self.assertTrue(self.connector.still_matches_notification(prepared,original,binding=fresh,rows=rows))
        self.assertFalse(self.connector.still_matches_notification(prepared,replace(original,body="changed"),binding=fresh,rows=rows))
        social_prepared=self.connector.prepare(original)
        self.assertFalse(self.connector.still_matches_notification(social_prepared,original,binding=fresh,rows=rows))
        for edit in (dict(server_owner=":1.9"),dict(provider_owner=":1.99"),
                     dict(incoming_handle="other"),dict(token="2"*64),dict(notification_id=43)):
            self.assertFalse(self.connector.still_matches_notification(prepared,original,binding=replace(fresh,**edit),rows=rows))
        rows[0]["recipients"]=["other@example.invalid"]
        self.assertFalse(self.connector.still_matches_notification(prepared,original,binding=fresh,rows=rows))
        rows[0]["recipients"]=[ORIGINAL.recipient]
        rows[0]["messages"][0]["outgoing"]=True
        self.assertFalse(self.connector.still_matches_notification(prepared,original,binding=fresh,rows=rows))
        rows[0]["messages"][0]["outgoing"]=False
        self.seat=False
        self.assertFalse(self.connector.still_matches_notification(prepared,original,binding=fresh,rows=rows))
        self.assertFalse(self.connector.status()["canSend"])
        self.assertFalse(self.connector.status()["grantEnabled"])

    def test_default_route_requires_exact_current_candidate(self):
        self.assertEqual(self.callback(),{"status":"SIGNED_IN"})
        prepared=self.connector.prepare(ORIGINAL)
        self.assertIsNotNone(prepared)
        self.assertEqual(prepared.route_scope,DEFAULT_ROUTE)
        self.assertIsNone(self.connector.prepare(replace(ORIGINAL,line="fixture-legacy-line")))
        self.route=replace(self.route,provider_owner=":1.99")
        self.assertFalse(self.connector.still_matches(prepared,ORIGINAL))
        self.route=None
        self.assertIsNone(self.connector.prepare(ORIGINAL))

    def test_mapping_loss_or_replacement_never_rebinds_active_session(self):
        self.assertEqual(self.callback(),{"status":"SIGNED_IN"})
        prepared=self.connector.prepare(ORIGINAL)
        self.assertIsNotNone(prepared)
        with sqlite3.connect(self.db) as db:
            db.execute("UPDATE provider_subjects SET principal_id='canonical-other'")
        self.assertFalse(self.connector.still_matches(prepared,ORIGINAL))
        self.assertIsNone(self.connector.prepare(ORIGINAL))
        with sqlite3.connect(self.db) as db:
            db.execute("UPDATE provider_subjects SET principal_id='canonical-fixture'")
        self.assertIsNone(self.connector.prepare(ORIGINAL))
    def test_authenticated_subject_without_canonical_mapping_is_not_phone_authority(self):
        with sqlite3.connect(self.db) as db:
            db.execute("DELETE FROM provider_subjects")
        self.assertEqual(self.callback(),{"status":"SIGNED_IN"})
        self.assertIsNone(self.connector.prepare(ORIGINAL))
        self.assertEqual(self.connector.status()["state"],"CANONICAL_PRINCIPAL_OR_ACTIVE_SEAT_REQUIRED")
        self.assertFalse(self.connector.status()["grantEnabled"])

    def test_bad_signature_does_not_create_connection_identity(self):
        self.mode="wrong-key"
        self.assertEqual(self.callback(),{"status":"SIGNED_OUT"})
        self.assertIsNone(self.connector.prepare(ORIGINAL))
    def test_valid_signature_wrong_nonce_refused(self):
        self.mode="wrong-nonce"
        self.assertEqual(self.callback(),{"status":"SIGNED_OUT"})
        self.assertIsNone(self.connector.prepare(ORIGINAL))
    def test_valid_signed_session_expires_without_route(self):
        self.assertEqual(self.callback(),{"status":"SIGNED_IN"})
        p=self.connector.prepare(ORIGINAL)
        self.assertIsNotNone(p)
        self.now+=121
        self.assertFalse(self.connector.still_matches(p,ORIGINAL))
        self.assertFalse(self.connector.status()["grantEnabled"])
if __name__=="__main__":unittest.main()
