"""Actual separate-process TLS handshake + exact signed read-only head.
Anonymous local connected streams only; synthetic certs, no real endpoints.
"""
import datetime as dt
import hashlib
import multiprocessing as mp
from pathlib import Path
import socket
import ssl
import time
import tempfile
import unittest
from dataclasses import replace

from cryptography import x509
from cryptography.hazmat.primitives import hashes
from cryptography.hazmat.primitives.asymmetric import ec, ed25519
from cryptography.hazmat.primitives.serialization import Encoding, PrivateFormat, NoEncryption
from cryptography.x509.oid import NameOID, ExtendedKeyUsageOID

import test_phone_custodian_head_wire as F
from test_phone_custodian_head_wire import (NOW, HEAD, public, sign,
    W, canonical, ENROLLMENT, PhoneC5Hold)
from PhoneCustodianTlsWire import PinnedTlsChannel
from PhoneCustodianContinuity import continuity_wire,PROOF
from PhoneCustodianProtocol import ROLES
from test_phone_custodian_continuity import transition


def subject(value):
    return x509.Name([x509.NameAttribute(NameOID.COMMON_NAME,value)])

def make_cert(name,key,issuer_cert,issuer_key,usage=None):
    now=dt.datetime.now(dt.timezone.utc)
    b=(x509.CertificateBuilder().subject_name(subject(name))
       .issuer_name(issuer_cert.subject if issuer_cert else subject(name))
       .public_key(key.public_key()).serial_number(x509.random_serial_number())
       .not_valid_before(now-dt.timedelta(days=1)).not_valid_after(now+dt.timedelta(days=1))
       .add_extension(x509.BasicConstraints(ca=usage is None,path_length=0 if usage is None else None),critical=True))
    if usage is not None:
        b=b.add_extension(x509.ExtendedKeyUsage([usage]),critical=False)
        if usage==ExtendedKeyUsageOID.SERVER_AUTH:
            b=b.add_extension(x509.SubjectAlternativeName([x509.DNSName(name)]),critical=False)
    return b.sign(issuer_key or key,hashes.SHA256())

def files(root):
    ca_key=ec.generate_private_key(ec.SECP256R1())
    ca=make_cert("Fixture CA",ca_key,None,None)
    (root/"ca.pem").write_bytes(ca.public_bytes(Encoding.PEM))
    result={}
    for role,name,usage in (("server","custodian.test",ExtendedKeyUsageOID.SERVER_AUTH),
                            ("client","gateway.test",ExtendedKeyUsageOID.CLIENT_AUTH)):
        key=ec.generate_private_key(ec.SECP256R1())
        cert=make_cert(name,key,ca,ca_key,usage)
        (root/(role+".pem")).write_bytes(cert.public_bytes(Encoding.PEM))
        f=root/(role+".key");f.write_bytes(key.private_bytes(Encoding.PEM,PrivateFormat.PKCS8,NoEncryption()));f.chmod(0o600)
        result[role]=hashlib.sha256(cert.public_bytes(Encoding.DER)).hexdigest()
    return result

def context(root,role,*,certificate=True):
    c=ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER if role=="server" else ssl.PROTOCOL_TLS_CLIENT)
    c.minimum_version=ssl.TLSVersion.TLSv1_3
    c.verify_mode=ssl.CERT_REQUIRED
    c.load_verify_locations(cafile=str(root/"ca.pem"))
    if certificate:c.load_cert_chain(str(root/(role+".pem")),str(root/(role+".key")))
    return c

def worker(raw,pipe,root,client_pin,mode):
    """New process creates its own separate history-signing key."""
    history=ed25519.Ed25519PrivateKey.generate()
    custody=ed25519.Ed25519PrivateKey.generate()
    pipe.send((public(history),public(custody)))
    pin,wire,sig=pipe.recv()
    try:
        enrolled=W.verify_enrollment(pin,wire,sig,now=NOW)
        c=context(Path(root),"server")
        if mode=="partial-frame":
            # Genuine authenticated TLS stream but deliberately truncated frame.
            raw.settimeout(3)
            with c.wrap_socket(raw,server_side=True) as s:
                s.recv(16384);s.sendall(b"\x00\x00\x00\x80{}")
            return
        with PinnedTlsChannel(raw,c,peer_fingerprint=client_pin,server_side=True,timeout=3) as channel:
            req,request_sig=channel.receive()
            q=W.verify_current_head_query(enrolled,req,request_sig,now=NOW)
            pipe.send("SIGNED_QUERY_ADMITTED")
            if mode=="delay":time.sleep(1)
            if mode=="continuity":
                end="c"*64
                receipt=W.current_head_receipt(q,req,head=end,sequence=10,now=NOW)
                edges=[]
                for i,(prev,head) in enumerate(((HEAD,"b"*64),("b"*64,end))):
                    edge=transition(q,prev,8+i,head,i)
                    edges.append((edge,sign(custody,ROLES["custody-spend"],edge)))
                proof=continuity_wire(q,req,receipt,sign(history,W.RECEIPT,receipt),edges)
                channel.send(proof,sign(history,PROOF,proof))
            else:
                response=W.current_head_receipt(q,req,head=HEAD,sequence=8,now=NOW)
                channel.send(response,sign(history,W.RECEIPT,response))
    except (PhoneC5Hold,OSError):
        pipe.send("HOLD")
    finally:
        raw.close();pipe.close()

class Tls(unittest.TestCase):
    def setUp(self):
        self.fixture=F.Wire();self.fixture.setUp()
    def roundtrip(self,mode,expected,*,bad_server_pin=False,bad_client_pin=False,hostname="custodian.test",certificate=True,timeout=3,require_continuity=False):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);pins=files(root)
            ctx=mp.get_context("spawn");a,b=socket.socketpair(socket.AF_UNIX,socket.SOCK_STREAM)
            parent,other=ctx.Pipe()
            p=ctx.Process(target=worker,args=(b,other,tmp,"0"*64 if bad_client_pin else pins["client"],mode))
            p.start();b.close();other.close()
            fixture=self.fixture
            try:
                self.assertTrue(parent.poll(5));history,custody=parent.recv()
                e=dict(fixture.record,rolePublicKeys=dict(fixture.record["rolePublicKeys"],**{"current-history":history.hex(),"custody-spend":custody.hex()}))
                wire=canonical(e);sig=sign(fixture.root,ENROLLMENT,wire)
                parent.send((fixture.pin,wire,sig))
                q=fixture.request(W.verify_enrollment(fixture.pin,wire,sig,now=NOW),require_continuity=require_continuity)
                if expected:
                    r=q.exchange_tls(a,context(root,"client"),peer_fingerprint=pins["server"],server_hostname=hostname,clock=lambda:NOW,timeout=3,require_continuity=require_continuity)
                    self.assertFalse(r["canSend"]);self.assertEqual(r["state"],"SIGNED_CONTIGUOUS_REFERENCE_HISTORY_HOLD" if require_continuity else "SIGNED_HEAD_OBSERVATION_HOLD")
                    self.assertTrue(parent.poll(5));self.assertEqual(parent.recv(),"SIGNED_QUERY_ADMITTED")
                else:
                    with self.assertRaises(PhoneC5Hold):
                        q.exchange_tls(a,context(root,"client",certificate=certificate),peer_fingerprint="0"*64 if bad_server_pin else pins["server"],server_hostname=hostname,clock=lambda:NOW,timeout=timeout,require_continuity=require_continuity)
                with self.assertRaises(PhoneC5Hold):
                    q.exchange_tls(a,context(root,"client"),peer_fingerprint=pins["server"],server_hostname=hostname,clock=lambda:NOW,timeout=3)
            finally:
                a.close();p.join(5)
                if p.is_alive():p.kill();p.join()
                parent.close()
                self.assertEqual(p.exitcode,0)
    def test_mutual_tls_signed_wire_and_retirement(self):
        self.roundtrip("normal",True)
    def test_continuity_actual_tls_no_downgrade(self):
        self.roundtrip("continuity",True,require_continuity=True)
        self.roundtrip("normal",False,require_continuity=True)
    def test_wrong_peer_pins_and_hostname(self):
        self.roundtrip("normal",False,bad_server_pin=True)
        self.roundtrip("normal",False,bad_client_pin=True)
        self.roundtrip("normal",False,hostname="wrong.test")
        self.roundtrip("normal",False,certificate=False)
    def test_truncated_authenticated_frame_unknown(self):
        self.roundtrip("partial-frame",False)
    def test_total_deadline_unknown(self):
        self.roundtrip("delay",False,timeout=.4)
    def test_unverified_context_refused_before_handshake(self):
        a,b=socket.socketpair(socket.AF_UNIX,socket.SOCK_STREAM)
        with a,b:
            c=ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT)
            c.check_hostname=False;c.verify_mode=ssl.CERT_NONE
            c.minimum_version=ssl.TLSVersion.TLSv1_3
            with self.assertRaises(PhoneC5Hold):PinnedTlsChannel(a,c,peer_fingerprint="0"*64,server_side=False,server_hostname="custodian.test")
            b.setblocking(False)
            with self.assertRaises(BlockingIOError):b.recv(1)
if __name__=="__main__":unittest.main()
