"""Disposable custodian-owned challenge issue/consume/recovery transaction.
No production trust, no active physical device, provider, install or Send.
"""
from dataclasses import replace
from pathlib import Path
import json
import os
from contextlib import closing
import multiprocessing as mp
import secrets
import sqlite3
import socket
import unittest

from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey
from cryptography.hazmat.primitives.serialization import Encoding, PrivateFormat, NoEncryption

import test_phone_connections_signed_preparation as I
import test_phone_custodian_head_wire as F
from PhoneCustodianChallengeWire import (IssueContext,prepare_issue,verify_issue_request,
    verify_lease,lease_wire,SignedIssueRequest,LEASE,ChallengeIssueExchange)
from PhoneCustodianProtocol import AUDIENCE,ROLE_RECORD,ROLES,PhoneC5Hold,canonical,_sha,_hold,_verify,_exact,_ref,HEX64,BASE_ROLE_FIELDS
from PhoneC5ReviewEvidence import prepare_review,_intent,_route_digest,verify_reference_evidence
from PhoneCustodianHeadWire import verify_enrollment
from PhoneCustodianTlsWire import PinnedTlsChannel
from test_phone_custodian_tls_wire import files,context as tls_context

# This local fixture is deliberately test-only; a desktop database cannot
# establish independently administered history or real active-seat proof.
class FixtureCustodian:
    def __init__(self,db,pin,enrollment_wire,enrollment_sig,custody_key):
        self.db=db;self.pin=pin;self.enrollment_wire=enrollment_wire;self.enrollment_sig=enrollment_sig;self.key=custody_key
    def current(self,db,q,peer):
        r=db.execute("SELECT head,seq,revocation,grant_ref,grant_gen,active,peer,binding FROM current WHERE id=1").fetchone()
        if r is None or tuple(r[:5])!=(q["previousHeadSha256"],q["previousSequence"],q["revocationGeneration"],q["grantRef"],q["grantGeneration"]) or r[5]!=1 or r[6]!=peer:
            _hold("FIXTURE_CURRENT_AUTHORITY_REFUSED")
        # Test-only independently supplied peer/seat observation, not asserted
        # by the request. Production C4b must provide verified native evidence.
        binding=json.loads(r[7])
        for k in ("principal","sessionRef","consumer","profile","routeScope","routeSha256","enrollmentRef","historyEpoch"):
            if type(q[k]) is not type(binding[k]) or q[k]!=binding[k]:_hold("FIXTURE_CURRENT_ENROLLMENT_SESSION_REFUSED")
        actual=json.loads(peer)
        for k in ("hostId","hostReleaseSha256","peerPid","peerUid","peerStartTicks","seatRef"):
            if type(q[k]) is not type(actual[k]) or q[k]!=actual[k]:_hold("FIXTURE_PEER_BINDING_REFUSED")
    def issue(self,request,peer,now):
        try:
            with closing(sqlite3.connect(self.db,timeout=3)) as db:
                db.execute("BEGIN IMMEDIATE")
                e=verify_enrollment(self.pin,self.enrollment_wire,self.enrollment_sig,now=now)
                q=verify_issue_request(e,request.wire,request.signature,now=now)
                self.current(db,q,peer)
                if db.execute("SELECT 1 FROM issued WHERE operation_id=? OR request_nonce=?",(q["operationId"],q["requestNonce"])).fetchone():_hold("FIXTURE_DUPLICATE_ISSUE")
                challenge=secrets.token_hex(32)
                w=lease_wire(q,request.wire,challenge=challenge,issued_at=now,expires_at=min(now+30,q["expiresAt"]))
                sig=F.sign(self.key,LEASE,w)
                db.execute("INSERT INTO issued VALUES (?,?,?,?,?,?,0,NULL,NULL)",(q["operationId"],q["requestNonce"],challenge,request.wire,w,sig))
                db.commit() # persist exact lease and nonce before any receipt
                return w,sig
        except sqlite3.Error:
            _hold("FIXTURE_ISSUE_UNKNOWN_HOLD")
    def consume(self,review_wire,requester,reviewer,peer,now):
        """Fixture-only exact signed approval and atomic one-use transition."""
        try:
            with closing(sqlite3.connect(self.db,timeout=3)) as db:
                db.execute("BEGIN IMMEDIATE")
                e=verify_enrollment(self.pin,self.enrollment_wire,self.enrollment_sig,now=now)
                intent=_intent(review_wire,now)
                self.current(db,intent,peer)
                row=db.execute("SELECT request_wire,lease_wire,consumed FROM issued WHERE operation_id=? AND challenge=?",(intent["operationId"],intent["challenge"])).fetchone()
                if row is None or row[2]!=0:_hold("FIXTURE_CHALLENGE_ALREADY_SPENT_OR_UNKNOWN")
                q=json.loads(row[0]);lease=json.loads(row[1])
                fields=set(intent)-{"schema","phase","challenge","issuedAt","expiresAt"}
                if any(type(intent[k]) is not type(q[k]) or intent[k]!=q[k] for k in fields) or intent["issuedAt"]!=lease["issuedAt"] or intent["expiresAt"]!=lease["expiresAt"]:
                    _hold("FIXTURE_EXACT_ORIGINAL_LEASE_REFUSED")
                # Same exact unchanged C5 signed review roles; this test reviewer
                # is NOT proof of authenticated human consent.
                base={k:intent[k] for k in ("consumer","operationId","grantRef","grantGeneration","revocationGeneration","challenge")}
                base.update(schema=ROLE_RECORD,audience=AUDIENCE,intentSha256=_sha(review_wire))
                enrollment=json.loads(self.enrollment_wire)
                for role,decision,signed in (("requester","ORIGINAL_REVIEW_REQUESTED",requester),("reviewer","EXACT_ORIGINAL_APPROVED",reviewer)):
                    wire,sig=signed
                    value=_exact(wire,BASE_ROLE_FIELDS)
                    _verify(bytes.fromhex(enrollment["rolePublicKeys"][role]),sig,wire,ROLES[role])
                    if canonical(dict(base,role=ROLES[role],decision=decision))!=wire:
                        _hold("FIXTURE_SIGNED_REVIEW_CHANGED")
                # Fixture genesis/head algorithm is NOT a production authority.
                next_head=_sha(b"PHONE_FIXTURE_HEAD\x00"+bytes.fromhex(intent["previousHeadSha256"])+bytes.fromhex(_sha(review_wire)))
                spend=canonical(dict(base,role=ROLES["custody-spend"],decision="SPENT",historyEpoch=intent["historyEpoch"],
                    previousHeadSha256=intent["previousHeadSha256"],previousSequence=intent["previousSequence"],
                    headSha256=next_head,sequence=intent["previousSequence"]+1))
                sig=F.sign(self.key,ROLES["custody-spend"],spend)
                if db.execute("UPDATE issued SET consumed=1,spend_wire=?,spend_sig=? WHERE operation_id=? AND consumed=0",(spend,sig,intent["operationId"])).rowcount!=1:
                    _hold("FIXTURE_CHALLENGE_RACE")
                if db.execute("UPDATE current SET head=?,seq=seq+1 WHERE id=1 AND head=? AND seq=?",(next_head,intent["previousHeadSha256"],intent["previousSequence"])).rowcount!=1:
                    _hold("FIXTURE_HISTORY_RACE")
                db.commit()
                return spend,sig
        except sqlite3.Error:
            _hold("FIXTURE_SPEND_UNKNOWN_HOLD")
    def current_history(self,operation_id,original_sha,read_nonce,history_signer):
        """Fixture-private atomic lookup and separate role response. No wire
        admission in this method; real owner must authenticate the query."""
        with closing(sqlite3.connect(self.db,timeout=3)) as db:
            db.execute("BEGIN IMMEDIATE")
            row=db.execute("SELECT request_wire,consumed,spend_wire FROM issued WHERE operation_id=?",(operation_id,)).fetchone()
            if not row or row[1]!=1:_hold("FIXTURE_CURRENT_ORIGINAL_REQUIRED")
            q=json.loads(row[0]);spend=json.loads(row[2])
            current=db.execute("SELECT head,seq,revocation,active FROM current WHERE id=1").fetchone()
            if not _ref(read_nonce,HEX64) or q["originalSha256"]!=original_sha or current!=(spend["headSha256"],spend["sequence"],spend["revocationGeneration"],1) or read_nonce in (q["requestNonce"],spend["challenge"]):
                _hold("FIXTURE_CURRENT_HISTORY_CHANGED")
            if db.execute("SELECT 1 FROM history_queries WHERE nonce=?",(read_nonce,)).fetchone():
                _hold("FIXTURE_HISTORY_QUERY_REPLAY")
            keys=BASE_ROLE_FIELDS|{"historyEpoch","headSha256","sequence"}
            history=canonical(dict({k:spend[k] for k in keys},role=ROLES["current-history"],decision="CURRENT",
                queryChallenge=read_nonce,originalState="SPENT_ORIGINAL"))
            sig=F.sign(history_signer,ROLES["current-history"],history)
            db.execute("INSERT INTO history_queries VALUES (?)",(read_nonce,));db.commit()
            return history,sig
    def lookup(self,operation_id,original_sha):
        # Local fixture-only recovery; production needs authenticated query.
        with closing(sqlite3.connect(self.db)) as db:
            row=db.execute("SELECT request_wire,consumed,spend_wire,spend_sig,lease_wire,lease_sig FROM issued WHERE operation_id=?",(operation_id,)).fetchone()
            if not row or json.loads(row[0])["originalSha256"]!=original_sha:_hold("FIXTURE_OUTCOME_REFUSED")
            return ("SPENT_REFERENCE_HOLD",row[2],row[3]) if row[1] else ("ISSUED_REFERENCE_HOLD",row[4],row[5])

def issue_worker(args,request,peer,now,pipe):
    try:
        db,pin,wire,sig,raw=args
        fixture=FixtureCustodian(db,pin,wire,sig,Ed25519PrivateKey.from_private_bytes(raw))
        try:
            result=fixture.issue(request,peer,now);pipe.send(("ISSUED_REFERENCE_HOLD",result))
        except PhoneC5Hold:pipe.send(("REFUSED",None))
    finally:pipe.close()

def lost_issue_ack_worker(args,request,peer,now):
    db,pin,wire,sig,raw=args
    custodian=FixtureCustodian(db,pin,wire,sig,Ed25519PrivateKey.from_private_bytes(raw))
    custodian.issue(request,peer,now)
    os._exit(72)


def lost_spend_ack_worker(args,review_wire,requester,reviewer,peer,now):
    db,pin,wire,sig,raw=args
    custodian=FixtureCustodian(db,pin,wire,sig,Ed25519PrivateKey.from_private_bytes(raw))
    custodian.consume(review_wire,requester,reviewer,peer,now)
    # Real process exits after durable commit without returning a receipt.
    os._exit(73)


def tls_issue_worker(args,raw,peer,root,client_pin,now,lost):
    db,pin,wire,sig,private=args
    custodian=FixtureCustodian(db,pin,wire,sig,Ed25519PrivateKey.from_private_bytes(private))
    try:
        # Actual TLS peer certificate pin independently selected by the test
        # owner, with the synthetic seat receipt separate from request bytes.
        with PinnedTlsChannel(raw,tls_context(Path(root),"server"),peer_fingerprint=client_pin,server_side=True,timeout=3) as channel:
            if json.loads(peer)["tlsFingerprint"]!=client_pin:_hold("FIXTURE_TLS_PEER_BINDING_CHANGED")
            request_wire,request_sig=channel.receive()
            lease=custodian.issue(SignedIssueRequest(request_wire,request_sig),peer,now)
            if lost:os._exit(72)
            channel.send(*lease)
    finally:raw.close()

class Challenge(I.Tests):
    def setup_request(self):
        self.assertEqual(self.callback(),{"status":"SIGNED_IN"})
        prepared=self.connector.prepare(I.ORIGINAL);self.assertIsNotNone(prepared)
        self.prepared=prepared
        f=F.Wire();f.setUp();self.f=f
        pin=replace(f.pin,principal=prepared.identity.principal_ref,route_sha256=_route_digest(prepared))
        record=dict(f.record,principal=pin.principal,routeSha256=pin.route_sha256,expiresAt=self.now+120)
        wire=canonical(record);sig=F.sign(f.root,F.ENROLLMENT,wire)
        self.enrolled=verify_enrollment(pin,wire,sig,now=self.now)
        self.ctx=IssueContext(pin.enrollment_ref,"fixture-grant",1,pin.revocation_generation,pin.history_epoch,F.HEAD,8,
            pin.host_id,pin.host_release_sha256,pin.provider_release_sha256,1234,1000,100,"fixture-seat",self.now,self.now+60)
        request=prepare_issue(self.connector,prepared,I.ORIGINAL,context=self.ctx,enrolled=self.enrolled,
            sign_request=f.roles["requester"].sign,now=self.now)
        self.peer=canonical(dict(hostId=pin.host_id,hostReleaseSha256=pin.host_release_sha256,peerPid=1234,peerUid=1000,peerStartTicks=100,seatRef="fixture-seat",tlsFingerprint="d"*64)).decode()
        self.cdb=str(Path(self.temp.name)/"custodian-fixture.sqlite")
        with closing(sqlite3.connect(self.cdb)) as db:
            db.executescript("""CREATE TABLE current(id INTEGER PRIMARY KEY,head TEXT,seq INTEGER,revocation INTEGER,grant_ref TEXT,grant_gen INTEGER,active INTEGER,peer TEXT,binding TEXT);
                CREATE TABLE issued(operation_id TEXT PRIMARY KEY,request_nonce TEXT UNIQUE,challenge TEXT UNIQUE,request_wire BLOB,lease_wire BLOB,lease_sig BLOB,consumed INTEGER,spend_wire BLOB,spend_sig BLOB);CREATE TABLE history_queries(nonce TEXT PRIMARY KEY);""")
            q=json.loads(request.wire);binding=canonical({k:q[k] for k in ("principal","sessionRef","consumer","profile","routeScope","routeSha256","enrollmentRef","historyEpoch")}).decode()
            db.execute("INSERT INTO current VALUES(1,?,?,?,?,?,?,?,?)",(F.HEAD,8,pin.revocation_generation,"fixture-grant",1,1,self.peer,binding));db.commit()
        self.custodian=FixtureCustodian(self.cdb,pin,wire,sig,f.roles["custody-spend"])
        self.args=(self.cdb,pin,wire,sig,f.roles["custody-spend"].private_bytes(Encoding.Raw,PrivateFormat.Raw,NoEncryption()))
        return request
    def approve(self,request,lease):
        observation=verify_lease(self.enrolled,request,*lease,now=self.now)
        self.assertFalse(observation.canSend);self.assertFalse(observation.independentChallengeVerified)
        review=prepare_review(self.connector,self.prepared,I.ORIGINAL,context=observation.context,now=self.now)
        intent=json.loads(review.wire)
        values={k:intent[k] for k in ("consumer","operationId","grantRef","grantGeneration","revocationGeneration","challenge")}
        values.update(schema=ROLE_RECORD,audience=AUDIENCE,intentSha256=_sha(review.wire))
        signed=[]
        for role,decision in (("requester","ORIGINAL_REVIEW_REQUESTED"),("reviewer","EXACT_ORIGINAL_APPROVED")):
            wire=canonical(dict(values,role=ROLES[role],decision=decision))
            signed.append((wire,F.sign(self.f.roles[role],ROLES[role],wire)))
        return review,tuple(signed)
    def test_issue_native_identity_and_exact_original_one_use(self):
        r=self.setup_request();self.assertNotIn(I.ORIGINAL.body.encode(),r.wire);self.assertNotIn(I.ORIGINAL.recipient.encode(),r.wire)
        lease=self.custodian.issue(r,self.peer,self.now)
        with self.assertRaises(PhoneC5Hold):self.custodian.issue(r,self.peer,self.now)
        review,(requester,reviewer)=self.approve(r,lease)
        spend=self.custodian.consume(review.wire,requester,reviewer,self.peer,self.now)
        # Join the actual existing C5 verifier to the exact durable fixture
        # spend and separately signed fresh history observation. Still HOLD.
        read_challenge=secrets.token_hex(32)
        history,history_sig=self.custodian.current_history(I.ORIGINAL.operation_id,self.prepared.original_sha256,read_challenge,self.f.roles["current-history"])
        with self.assertRaises(PhoneC5Hold):self.custodian.current_history(I.ORIGINAL.operation_id,self.prepared.original_sha256,read_challenge,self.f.roles["current-history"])
        evidence=verify_reference_evidence(review,enrollment_wire=self.custodian.enrollment_wire,
            enrollment_signature=self.custodian.enrollment_sig,reference_root_public=self.custodian.pin.root_public,
            requester_wire=requester[0],requester_signature=requester[1],reviewer_wire=reviewer[0],reviewer_signature=reviewer[1],
            spend_wire=spend[0],spend_signature=spend[1],history_wire=history,history_signature=history_sig,
            expected_enrollment_ref=self.ctx.enrollment_ref,readback_challenge=read_challenge,now=self.now)
        self.assertFalse(evidence["canSend"]);self.assertFalse(evidence["durableOriginalSpendVerified"])
        with self.assertRaises(PhoneC5Hold):self.custodian.consume(review.wire,requester,reviewer,self.peer,self.now)
        self.assertEqual(self.custodian.lookup(I.ORIGINAL.operation_id,self.prepared.original_sha256),("SPENT_REFERENCE_HOLD",*spend))
        with self.assertRaises(PhoneC5Hold):self.custodian.lookup(I.ORIGINAL.operation_id,"f"*64)
        with closing(sqlite3.connect(self.cdb)) as db:db.execute("UPDATE current SET revocation=revocation+1,active=0");db.commit()
        with self.assertRaises(PhoneC5Hold):self.custodian.current_history(I.ORIGINAL.operation_id,self.prepared.original_sha256,secrets.token_hex(32),self.f.roles["current-history"])
        self.assertEqual(self.custodian.lookup(I.ORIGINAL.operation_id,self.prepared.original_sha256),("SPENT_REFERENCE_HOLD",*spend))
    def test_actual_spawned_duplicate_issue_race(self):
        r=self.setup_request();ctx=mp.get_context("spawn")
        processes=[];pipes=[]
        for _ in range(2):
            parent,child=ctx.Pipe(False)
            p=ctx.Process(target=issue_worker,args=(self.args,r,self.peer,self.now,child))
            p.start();child.close();processes.append(p);pipes.append(parent)
        try:
            outcomes=[]
            for pipe in pipes:
                self.assertTrue(pipe.poll(5));outcomes.append(pipe.recv()[0])
            self.assertCountEqual(outcomes,["ISSUED_REFERENCE_HOLD","REFUSED"])
        finally:
            for p in processes:
                p.join(5)
                if p.is_alive():p.kill();p.join()
                self.assertEqual(p.exitcode,0)
            for pipe in pipes:pipe.close()
    def test_lost_issue_ack_exact_lease_recovery_and_replay_fence(self):
        r=self.setup_request();ctx=mp.get_context("spawn")
        p=ctx.Process(target=lost_issue_ack_worker,args=(self.args,r,self.peer,self.now))
        p.start();p.join(5)
        if p.is_alive():p.kill();p.join()
        self.assertEqual(p.exitcode,72)
        recovered=self.custodian.lookup(I.ORIGINAL.operation_id,self.prepared.original_sha256)
        self.assertEqual(recovered[0],"ISSUED_REFERENCE_HOLD")
        observation=verify_lease(self.enrolled,r,*recovered[1:],now=self.now)
        self.assertFalse(observation.canSend)
        with self.assertRaises(PhoneC5Hold):self.custodian.issue(r,self.peer,self.now)
        edited=replace(I.ORIGINAL,body="different synthetic original")
        prepared=self.connector.prepare(edited)
        changed=prepare_issue(self.connector,prepared,edited,context=self.ctx,enrolled=self.enrolled,
            sign_request=self.f.roles["requester"].sign,now=self.now)
        with self.assertRaises(PhoneC5Hold):self.custodian.issue(changed,self.peer,self.now)
        data=canonical(dict(json.loads(r.wire),operationId="new-operation-same-nonce"))
        replay=SignedIssueRequest(data,F.sign(self.f.roles["requester"],json.loads(data)["schema"],data))
        with self.assertRaises(PhoneC5Hold):self.custodian.issue(replay,self.peer,self.now)
    def test_lost_spend_ack_restart_recovers_exact_without_retry(self):
        r=self.setup_request();lease=self.custodian.issue(r,self.peer,self.now)
        review,(requester,reviewer)=self.approve(r,lease)
        ctx=mp.get_context("spawn")
        p=ctx.Process(target=lost_spend_ack_worker,args=(self.args,review.wire,requester,reviewer,self.peer,self.now))
        p.start();p.join(5)
        if p.is_alive():p.kill();p.join()
        self.assertEqual(p.exitcode,73)
        recovered=self.custodian.lookup(I.ORIGINAL.operation_id,self.prepared.original_sha256)
        self.assertEqual(recovered[0],"SPENT_REFERENCE_HOLD")
        _verify(self.enrolled.custody_spend_key,recovered[2],recovered[1],ROLES["custody-spend"])
        self.assertEqual(json.loads(recovered[1])["intentSha256"],_sha(review.wire))
        with self.assertRaises(PhoneC5Hold):self.custodian.consume(review.wire,requester,reviewer,self.peer,self.now)
    def tls_issue_case(self,lost):
        r=self.setup_request();root=Path(self.temp.name);pins=files(root)
        peer=canonical(dict(json.loads(self.peer),tlsFingerprint=pins["client"])).decode()
        with closing(sqlite3.connect(self.cdb)) as db:db.execute("UPDATE current SET peer=?",(peer,));db.commit()
        ctx=mp.get_context("spawn");a,b=socket.socketpair(socket.AF_UNIX,socket.SOCK_STREAM)
        p=ctx.Process(target=tls_issue_worker,args=(self.args,b,peer,str(root),pins["client"],self.now,lost))
        p.start();b.close()
        exchange=ChallengeIssueExchange(self.enrolled,r,now=self.now)
        try:
            if lost:
                with self.assertRaises(PhoneC5Hold):exchange.exchange_tls(a,tls_context(root,"client"),peer_fingerprint=pins["server"],
                    server_hostname="custodian.test",clock=lambda:self.now,timeout=3)
                p.join(5)
                exact=self.custodian.lookup(I.ORIGINAL.operation_id,self.prepared.original_sha256)
                self.assertFalse(verify_lease(self.enrolled,r,*exact[1:],now=self.now).canSend)
            else:
                observed=exchange.exchange_tls(a,tls_context(root,"client"),peer_fingerprint=pins["server"],
                    server_hostname="custodian.test",clock=lambda:self.now,timeout=3)
                self.assertFalse(observed.canSend)
                exact=self.custodian.lookup(I.ORIGINAL.operation_id,self.prepared.original_sha256)
                self.assertEqual(verify_lease(self.enrolled,r,*exact[1:],now=self.now).context,observed.context)
            with self.assertRaises(PhoneC5Hold):
                exchange.exchange_tls(a,tls_context(root,"client"),peer_fingerprint=pins["server"],server_hostname="custodian.test",clock=lambda:self.now)
        finally:
            a.close();p.join(5)
            if p.is_alive():p.kill();p.join()
            self.assertEqual(p.exitcode,72 if lost else 0)
    def test_actual_mutual_tls_issue_and_receive_only_once(self):
        self.tls_issue_case(False)
    def test_actual_tls_loss_after_commit_never_reissues(self):
        self.tls_issue_case(True)
    def test_changed_source_after_signing_never_returns_request(self):
        self.setup_request()
        def changed(data):
            sig=self.f.roles["requester"].sign(data)
            self.seat=False
            return sig
        with self.assertRaises(PhoneC5Hold):
            prepare_issue(self.connector,self.prepared,I.ORIGINAL,context=self.ctx,enrolled=self.enrolled,sign_request=changed,now=self.now)
    def test_owner_current_epoch_and_session_are_independent_of_signature(self):
        r=self.setup_request()
        with closing(sqlite3.connect(self.cdb)) as db:
            old=json.loads(db.execute("SELECT binding FROM current WHERE id=1").fetchone()[0])
            for field,value in (("sessionRef","replacement-session"),("historyEpoch","a"*32)):
                db.execute("UPDATE current SET binding=?",(canonical(dict(old,**{field:value})).decode(),));db.commit()
                with self.assertRaises(PhoneC5Hold):self.custodian.issue(r,self.peer,self.now)
            db.execute("UPDATE current SET binding=?",(canonical(old).decode(),));db.commit()
        self.assertIsNotNone(self.custodian.issue(r,self.peer,self.now))
    def test_owner_current_peer_revocation_and_exact_lease(self):
        r=self.setup_request()
        with self.assertRaises(PhoneC5Hold):self.custodian.issue(r,self.peer.replace("fixture-seat","bad-seat"),self.now)
        lease=self.custodian.issue(r,self.peer,self.now)
        fake=canonical(dict(json.loads(lease[0]),originalSha256="f"*64))
        with self.assertRaises(PhoneC5Hold):verify_lease(self.enrolled,r,fake,F.sign(self.f.roles["custody-spend"],LEASE,fake),now=self.now)
        review,(requester,reviewer)=self.approve(r,lease)
        with self.assertRaises(PhoneC5Hold):self.custodian.consume(review.wire,requester,reviewer,self.peer,self.now+31)
        with closing(sqlite3.connect(self.cdb)) as db:db.execute("UPDATE current SET revocation=revocation+1,active=0");db.commit()
        with self.assertRaises(PhoneC5Hold):self.custodian.consume(review.wire,requester,reviewer,self.peer,self.now)
        self.assertEqual(self.custodian.lookup(I.ORIGINAL.operation_id,self.prepared.original_sha256)[0],"ISSUED_REFERENCE_HOLD")
if __name__=="__main__":unittest.main()
