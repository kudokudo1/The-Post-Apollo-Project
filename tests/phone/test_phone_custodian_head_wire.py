"""Actual split-process signed PHONE head observations. All fictional only."""
import hashlib
from concurrent.futures import ThreadPoolExecutor
import json
import multiprocessing as mp
import os
from pathlib import Path
import socket
import sys
import unittest
from dataclasses import replace
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey
from cryptography.hazmat.primitives.serialization import Encoding, PublicFormat

ROOT=Path(__file__).resolve().parents[2]
for d in ("services/connections/phone","services/phone"):
    sys.path.insert(0,str(ROOT/d))
import PhoneCustodianHeadWire as W
from PhoneCustodianProtocol import (AUDIENCE,ENROLLMENT,ROLE_NAMES,PhoneC5Hold,
    canonical,_domain)

NOW=1700000000
HEAD="a"*64
PROFILE="123e4567-e89b-42d3-a456-426614174000"

def public(key):
    return key.public_key().public_bytes(Encoding.Raw,PublicFormat.Raw)

def sign(key,domain,wire):
    return key.sign(_domain(domain)+wire)

def child(sock,pipe,mode):
    # spawned interpreter owns a freshly generated history key; never receives
    # requester or enrollment root private keys. No real services or network.
    history=Ed25519PrivateKey.generate()
    sock.settimeout(3)
    pipe.send(public(history))
    pin,wire,sig=pipe.recv()
    try:
        e=W.verify_enrollment(pin,wire,sig,now=NOW)
        qwire,qsig=W.receive_packet(sock)
        q=W.verify_current_head_query(e,qwire,qsig,now=NOW)
        if mode=="death":return
        reply=W.current_head_receipt(q,qwire,head=HEAD,sequence=8,now=NOW)
        if mode=="wrong-signer":history=Ed25519PrivateKey.generate()
        sock.send(W.packet(reply,sign(history,W.RECEIPT,reply)))
    finally:
        sock.close();pipe.close()

class Wire(unittest.TestCase):
    def setUp(self):
        self.root=Ed25519PrivateKey.generate()
        self.roles={k:Ed25519PrivateKey.generate() for k in ROLE_NAMES}
        self.pin=W.ExpectedEnrollment(public(self.root),hashlib.sha256(public(self.root)).hexdigest(),
            "1"*32,"fixture-principal",PROFILE,"2"*64,"fixture-host","3"*64,"4"*64,
            "5"*32,7,4,W.SOCIAL)
        self.record=dict(schema=ENROLLMENT,audience=AUDIENCE,enrollmentRef=self.pin.enrollment_ref,
            principal=self.pin.principal,profile=PROFILE,routeSha256=self.pin.route_sha256,
            hostId=self.pin.host_id,hostReleaseSha256=self.pin.host_release_sha256,
            providerReleaseSha256=self.pin.provider_release_sha256,historyEpoch=self.pin.history_epoch,
            minimumSequence=5,revocationGeneration=7,consumers=[W.SOCIAL],expiresAt=NOW+120,
            rolePublicKeys={k:public(v).hex() for k,v in self.roles.items()})
    def enrollment(self,record=None,pin=None):
        wire=canonical(self.record if record is None else record)
        return W.verify_enrollment(self.pin if pin is None else pin,wire,sign(self.root,ENROLLMENT,wire),now=NOW)
    def request(self,enrolled=None,**kwargs):
        return W.CurrentHeadQuery(enrolled or self.enrollment(),known_head=HEAD,known_sequence=8,
            sign_request=self.roles["requester"].sign,now=NOW,**kwargs)
    def reply(self,q,**updates):
        value=W.verify_current_head_query(q.enrolled,q.wire,q.signature,now=NOW)
        raw=W.current_head_receipt(value,q.wire,head=HEAD,sequence=8,now=NOW)
        record=dict(json.loads(raw),**updates);wire=canonical(record)
        return wire,sign(self.roles["current-history"],W.RECEIPT,wire)
    def test_real_spawned_signed_roundtrip_and_loss(self):
        ctx=mp.get_context("spawn")
        for mode in ("normal","death","wrong-signer"):
            a,b=socket.socketpair(socket.AF_UNIX,socket.SOCK_SEQPACKET)
            parent,other=ctx.Pipe()
            p=ctx.Process(target=child,args=(b,other,mode))
            p.start();b.close();other.close();a.settimeout(3)
            try:
                self.assertTrue(parent.poll(5),"spawned history signer did not return public key")
                history=parent.recv()
                record=dict(self.record,rolePublicKeys=dict(self.record["rolePublicKeys"],**{"current-history":history.hex()}))
                wire=canonical(record);sig=sign(self.root,ENROLLMENT,wire)
                parent.send((self.pin,wire,sig))
                q=self.request(W.verify_enrollment(self.pin,wire,sig,now=NOW))
                if mode=="normal":
                    response=q.exchange(a,clock=lambda:NOW)
                    self.assertEqual(response["state"],"SIGNED_HEAD_OBSERVATION_HOLD")
                    self.assertFalse(response["canSend"]);self.assertFalse(response["independentCustodianVerified"])
                else:
                    with self.assertRaises(PhoneC5Hold):q.exchange(a,clock=lambda:NOW)
                with self.assertRaises(PhoneC5Hold):q.exchange(a,clock=lambda:NOW)
            finally:
                a.close();parent.close();p.join(5)
                if p.is_alive():p.kill();p.join()
                self.assertEqual(p.exitcode,0)
    def test_reject_wrong_root_role_alias_scope_generation_expiry(self):
        for pin in (replace(self.pin,root_fingerprint="0"*64),
                    replace(self.pin,root_public=public(Ed25519PrivateKey.generate())),
                    replace(self.pin,consumer=W.NOTIFICATIONS),
                    replace(self.pin,revocation_generation=8),
                    replace(self.pin,profile="invalid")):
            with self.assertRaises(PhoneC5Hold):self.enrollment(pin=pin)
        for record in (dict(self.record,expiresAt=NOW),
                       dict(self.record,rolePublicKeys=dict(self.record["rolePublicKeys"],reviewer=self.record["rolePublicKeys"]["requester"])),
                       dict(self.record,minimumSequence=True)):
            with self.assertRaises(PhoneC5Hold):self.enrollment(record=record)
    def test_query_signature_scope_and_floor_refused(self):
        q=self.request()
        for update in ({"consumer":W.NOTIFICATIONS},{"knownSequence":4},{"nonce":"x"},
                       {"minimumSequence":4},{"expiresAt":NOW+121},{"revocationGeneration":8}):
            raw=canonical(dict(json.loads(q.wire),**update))
            with self.assertRaises(PhoneC5Hold):W.verify_current_head_query(q.enrolled,raw,sign(self.roles["requester"],W.QUERY,raw),now=NOW)
        with self.assertRaises(PhoneC5Hold):W.verify_current_head_query(q.enrolled,q.wire,sign(self.roles["reviewer"],W.QUERY,q.wire),now=NOW)
    def test_invalid_query_never_calls_signer(self):
        calls=[]
        def sign_invalid(raw):
            calls.append(raw)
            return self.roles["requester"].sign(raw)
        with self.assertRaises(PhoneC5Hold):
            W.CurrentHeadQuery(self.enrollment(),known_head="bad",known_sequence=2,sign_request=sign_invalid,now=NOW)
        self.assertEqual(calls,[])
    def test_stale_fork_replay_domain_and_one_attempt(self):
        for updates in ({"sequence":7},{"headSha256":"b"*64},{"sequence":9},
                        {"nonce":"b"*64},{"querySha256":"c"*64},{"consumer":W.NOTIFICATIONS},
                        {"issuedAt":NOW+1},{"expiresAt":NOW},{"revocationGeneration":8}):
            q=self.request();r=self.reply(q,**updates)
            with self.assertRaises(PhoneC5Hold):q.accept(*r,now=NOW)
            with self.assertRaises(PhoneC5Hold):q.accept(*self.reply(q),now=NOW)
        q=self.request();r=self.reply(q);other=self.request()
        with self.assertRaises(PhoneC5Hold):other.accept(*r,now=NOW)
        wire,sig=r
        with self.assertRaises(PhoneC5Hold):q.accept(wire,sign(self.roles["requester"],W.RECEIPT,wire),now=NOW)
    def test_separate_notification_scope_and_concurrent_retirement(self):
        pin=replace(self.pin,consumer=W.NOTIFICATIONS)
        enrolled=self.enrollment(record=dict(self.record,consumers=[W.NOTIFICATIONS]),pin=pin)
        q=self.request(enrolled)
        receipt=self.reply(q)
        def accept():
            try:return q.accept(*receipt,now=NOW)["state"]
            except PhoneC5Hold:return "REFUSED"
        with ThreadPoolExecutor(2) as pool:
            results=list(pool.map(lambda _:accept(),range(2)))
        self.assertCountEqual(results,["REFUSED","SIGNED_HEAD_OBSERVATION_HOLD"])
    def test_signed_advance_needs_continuity_never_positive(self):
        q=self.request()
        r=q.accept(*self.reply(q,headSha256="b"*64,sequence=9),now=NOW)
        self.assertEqual(r["state"],"SIGNED_ADVANCE_CONTINUITY_REQUIRED_HOLD")
        self.assertFalse(r["independentCurrentHistoryVerified"]);self.assertFalse(r["productionAuthority"])
    def test_ancillary_zero_payload_cleanup_and_exact_frame(self):
        import array
        a,b=socket.socketpair(socket.AF_UNIX,socket.SOCK_SEQPACKET);a.settimeout(1)
        with a,b,open("/dev/null","rb") as f:
            before=set(os.listdir("/proc/self/fd"))
            b.sendmsg([b""],[(socket.SOL_SOCKET,socket.SCM_RIGHTS,array.array("i",[f.fileno()]))])
            with self.assertRaises(PhoneC5Hold):W.receive_packet(a)
            self.assertEqual(set(os.listdir("/proc/self/fd")),before)
            for raw in (b'{"wire":"00","wire":"00","signature":"00"}',b'{"signature":"ZZ","wire":"00"}',b"x"*17000):
                b.send(raw)
                with self.assertRaises(PhoneC5Hold):W.receive_packet(a)
if __name__=="__main__":unittest.main()
