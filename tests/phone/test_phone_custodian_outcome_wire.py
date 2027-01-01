"""Read-only authenticated outcome wire against disposable owner storage."""
from contextlib import closing
import json
import multiprocessing as mp
from pathlib import Path
import socket
import sqlite3
import unittest

from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey
from cryptography.hazmat.primitives.serialization import Encoding, PrivateFormat, NoEncryption
import test_phone_custodian_challenge_wire as C
import test_phone_custodian_head_wire as F
from test_phone_custodian_tls_wire import files,context as tls_context
import test_phone_connections_signed_preparation as I
from PhoneCustodianOutcomeWire import (RecoveryContext,prepare_outcome_query,verify_outcome_query,verify_outcome,OutcomeExchange,
    outcome_receipt_wire,RECEIPT,ISSUED,SPENT,UNKNOWN,SignedOutcomeRequest)
from PhoneCustodianTlsWire import PinnedTlsChannel
from PhoneCustodianHeadWire import verify_enrollment
from PhoneCustodianProtocol import PhoneC5Hold,canonical,_hold,_sha


def fixture_outcome(db_path,enrolled,original,request,peer,history_key,now):
    """Internal test-only owner transaction, no production trust claims."""
    with closing(sqlite3.connect(db_path,timeout=3)) as db:
        db.execute("BEGIN IMMEDIATE")
        q=verify_outcome_query(enrolled,original,request.wire,request.signature,now=now)
        current=db.execute("SELECT revocation,active,peer,binding FROM current WHERE id=1").fetchone()
        if not current or current[:3]!=(q["revocationGeneration"],1,peer):
            _hold("FIXTURE_OUTCOME_CURRENT_AUTHORITY_REFUSED")
        binding=json.loads(current[3]);old=json.loads(original.wire);actual=json.loads(peer)
        for k in ("principal","sessionRef","consumer","enrollmentRef","historyEpoch"):
            if q[k]!=binding[k]:_hold("FIXTURE_OUTCOME_CURRENT_BINDING_REFUSED")
        for k in ("profile","routeScope","routeSha256"):
            if old[k]!=binding[k]:_hold("FIXTURE_OUTCOME_ROUTE_REFUSED")
        for k in ("hostId","hostReleaseSha256","peerPid","peerUid","peerStartTicks","seatRef"):
            if q[k]!=actual[k]:_hold("FIXTURE_OUTCOME_PEER_REFUSED")
        if db.execute("SELECT 1 FROM history_queries WHERE nonce=?",(q["queryNonce"],)).fetchone():_hold("FIXTURE_OUTCOME_NONCE_REPLAY")
        row=db.execute("SELECT request_wire,lease_wire,lease_sig,consumed,spend_wire,spend_sig FROM issued WHERE operation_id=?",(q["operationId"],)).fetchone()
        state=UNKNOWN;lease=None;spend=None
        if row and _sha(row[0])==q["originalRequestSha256"] and json.loads(row[0])["originalSha256"]==q["originalSha256"]:
            if not row[3]:state=ISSUED;lease=(row[1],row[2])
            elif row[4] and json.loads(row[4])["intentSha256"]==q["reviewSha256"]:
                state=SPENT;lease=(row[1],row[2]);spend=(row[4],row[5])
        wire=outcome_receipt_wire(q,request.wire,state=state,lease=lease,spend=spend,now=now)
        sig=F.sign(history_key,RECEIPT,wire)
        db.execute("INSERT INTO history_queries VALUES (?)",(q["queryNonce"],));db.commit()
        return wire,sig

def tls_recovery_worker(raw,args,original,peer,root,client_pin,now):
    db,pin,enrollment_wire,enrollment_sig,history_raw=args
    e=verify_enrollment(pin,enrollment_wire,enrollment_sig,now=now)
    key=Ed25519PrivateKey.from_private_bytes(history_raw)
    try:
        with PinnedTlsChannel(raw,tls_context(Path(root),"server"),peer_fingerprint=client_pin,server_side=True,timeout=3) as channel:
            if json.loads(peer)["tlsFingerprint"]!=client_pin:_hold("FIXTURE_OUTCOME_TLS_PIN_REFUSED")
            wire,sig=channel.receive()
            response=fixture_outcome(db,e,original,SignedOutcomeRequest(wire,sig),peer,key,now)
            channel.send(*response)
    except PhoneC5Hold:pass
    finally:raw.close()

class Recovery(unittest.TestCase):
    @classmethod
    def setUpClass(cls):C.Challenge.setUpClass()
    def setUp(self):
        self.f=C.Challenge();self.f.setUp();self.addCleanup(self.f.doCleanups)
        self.original=self.f.setup_request()
    def request(self,review=None):
        f=self.f;c=f.ctx
        ctx=RecoveryContext(c.host_id,c.host_release_sha256,c.peer_pid,c.peer_uid,c.peer_start_ticks,c.seat_ref,f.now,f.now+15)
        return prepare_outcome_query(f.host,f.enrolled,self.original,context=ctx,
            review_sha256=None if review is None else _sha(review.wire),sign_request=f.f.roles["requester"].sign,now=f.now)
    def receipt(self,request,peer=None):
        f=self.f
        return fixture_outcome(f.cdb,f.enrolled,self.original,request,peer or f.peer,f.f.roles["current-history"],f.now)
    def assert_hold(self,response,state):
        self.assertEqual(response["state"],state)
        for k in ("productionAuthority","canSend","safeToRetry","providerAcceptanceVerified","providerDeliveryVerified","independentOutcomeVerified"):
            self.assertFalse(response[k])
    def test_unknown_always_hold_and_nonce_not_reused(self):
        q=self.request()
        r=self.receipt(q)
        self.assert_hold(verify_outcome(self.f.enrolled,self.original,q,*r,now=self.f.now),UNKNOWN)
        with self.assertRaises(PhoneC5Hold):self.receipt(q)
    def test_historical_issued_after_expiry_no_provider_route_needed(self):
        f=self.f;lease=f.custodian.issue(self.original,f.peer,f.now)
        # Both issue request and lease have expired; current Identity still fresh.
        f.now+=75
        def forbidden(_):raise AssertionError("provider route touched during recovery")
        f.connector._observe_route=forbidden
        q=self.request()
        self.assert_hold(verify_outcome(f.enrolled,self.original,q,*self.receipt(q),now=f.now),ISSUED)
        with self.assertRaises(PhoneC5Hold):f.custodian.issue(self.original,f.peer,f.now)
    def test_new_signed_identity_session_same_principal_can_recover(self):
        f=self.f;f.custodian.issue(self.original,f.peer,f.now)
        old=json.loads(self.original.wire)["sessionRef"]
        f.host.logout()
        # One login per host lifecycle; construct a fresh owner using the
        # verified fixture's public inputs, never clear a revoked host flag.
        f.host=I.DesktopHostLifecycle(config=I.HostLifecycleConfig(
            issuer=I.ISSUER,authorization_endpoint=I.AUTH,client_id="fixture-client",
            api_audience="fictional-api",runtime_directory=Path(f.temp.name)),browser_open=f.urls.append,
            exchange_and_verify=f.exchange.exchange_and_verify,api_get=lambda _:None,clock=lambda:f.now,
            session_is_active=lambda:f.seat,resolve_connection_principal=f.owner.resolve_principal)
        f.addCleanup(f.host.close)
        # Existing test-only mounted native session seam avoids real socket/listener.
        f.host._session=I.DesktopSessionHost(config=I.TrustedHostConfig(
            issuer=I.ISSUER,authorization_endpoint=I.AUTH,client_id="fixture-client",
            redirect_uri=I.REDIRECT,api_audience="fictional-api"),browser_open=f.urls.append,
            exchange_and_verify=f.exchange.exchange_and_verify,api_get=lambda _:None,
            clock=lambda:f.now,resolve_connection_principal=f.owner.resolve_principal)
        f.host._status="STARTED"
        self.assertEqual(f.callback(),{"status":"SIGNED_IN"})
        identity=f.host.private_connections_identity()
        self.assertNotEqual(identity.session_ref,old)
        # Fixture authority receives current authenticated session; old original
        # remains immutable. Production C4b needs this current binding from its
        # independently controlled active-seat witness, not caller assertions.
        with closing(sqlite3.connect(f.cdb)) as db:
            binding=json.loads(db.execute("SELECT binding FROM current WHERE id=1").fetchone()[0])
            binding["sessionRef"]=identity.session_ref
            db.execute("UPDATE current SET binding=?",(canonical(binding).decode(),));db.commit()
        q=self.request()
        self.assertEqual(json.loads(q.wire)["sessionRef"],identity.session_ref)
        self.assert_hold(verify_outcome(f.enrolled,self.original,q,*self.receipt(q),now=f.now),ISSUED)
    def test_spent_exact_review_and_wrong_signature_or_replay(self):
        f=self.f;lease=f.custodian.issue(self.original,f.peer,f.now)
        review,(requester,reviewer)=f.approve(self.original,lease)
        f.custodian.consume(review.wire,requester,reviewer,f.peer,f.now)
        q=self.request(review);r=self.receipt(q)
        self.assert_hold(verify_outcome(f.enrolled,self.original,q,*r,now=f.now,review_wire=review.wire),SPENT)
        with self.assertRaises(PhoneC5Hold):verify_outcome(f.enrolled,self.original,q,*r,now=f.now)
        with self.assertRaises(PhoneC5Hold):verify_outcome(f.enrolled,self.original,self.request(review),*r,now=f.now,review_wire=review.wire)
        with self.assertRaises(PhoneC5Hold):verify_outcome(f.enrolled,self.original,q,r[0],F.sign(f.f.roles["custody-spend"],RECEIPT,r[0]),now=f.now,review_wire=review.wire)
        # No matching review reference => UNKNOWN, not disclosure without scope.
        q2=self.request()
        self.assert_hold(verify_outcome(f.enrolled,self.original,q2,*self.receipt(q2),now=f.now),UNKNOWN)
    def test_current_identity_and_owner_revocation_refuse(self):
        f=self.f;q=self.request()
        with closing(sqlite3.connect(f.cdb)) as db:db.execute("UPDATE current SET active=0,revocation=revocation+1");db.commit()
        with self.assertRaises(PhoneC5Hold):self.receipt(q)
        f.seat=False
        with self.assertRaises(PhoneC5Hold):self.request()
    def test_exchange_logout_before_traffic_refuses(self):
        f=self.f;q=self.request();ex=OutcomeExchange(f.host,f.enrolled,self.original,q,now=f.now)
        f.host.logout()
        a,b=socket.socketpair(socket.AF_UNIX,socket.SOCK_STREAM)
        with a,b:
            with self.assertRaises(PhoneC5Hold):
                ex.exchange_tls(a,None,peer_fingerprint="0"*64,server_hostname="custodian.test",clock=lambda:f.now)
            b.setblocking(False)
            with self.assertRaises(BlockingIOError):b.recv(1)
    def test_actual_authenticated_tls_recovery_spent_and_retired(self):
        f=self.f;lease=f.custodian.issue(self.original,f.peer,f.now)
        review,(requester,reviewer)=f.approve(self.original,lease)
        f.custodian.consume(review.wire,requester,reviewer,f.peer,f.now)
        root=Path(f.temp.name);pins=files(root)
        peer=canonical(dict(json.loads(f.peer),tlsFingerprint=pins["client"])).decode()
        with closing(sqlite3.connect(f.cdb)) as db:db.execute("UPDATE current SET peer=?",(peer,));db.commit()
        q=self.request(review)
        args=(f.cdb,f.custodian.pin,f.custodian.enrollment_wire,f.custodian.enrollment_sig,
            f.f.roles["current-history"].private_bytes(Encoding.Raw,PrivateFormat.Raw,NoEncryption()))
        ctx=mp.get_context("spawn");a,b=socket.socketpair(socket.AF_UNIX,socket.SOCK_STREAM)
        p=ctx.Process(target=tls_recovery_worker,args=(b,args,self.original,peer,str(root),pins["client"],f.now))
        p.start();b.close()
        ex=OutcomeExchange(f.host,f.enrolled,self.original,q,now=f.now)
        try:
            result=ex.exchange_tls(a,tls_context(root,"client"),peer_fingerprint=pins["server"],
                server_hostname="custodian.test",review_wire=review.wire,clock=lambda:f.now,timeout=3)
            self.assert_hold(result,SPENT)
            with self.assertRaises(PhoneC5Hold):
                ex.exchange_tls(a,tls_context(root,"client"),peer_fingerprint=pins["server"],
                    server_hostname="custodian.test",review_wire=review.wire,clock=lambda:f.now)
        finally:
            a.close();p.join(5)
            if p.is_alive():p.kill();p.join()
            self.assertEqual(p.exitcode,0)
if __name__=="__main__":unittest.main()
