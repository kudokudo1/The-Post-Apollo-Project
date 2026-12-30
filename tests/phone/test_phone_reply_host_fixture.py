"""Actual Unix packet sender + durable original-operation fixture; no real phone."""
import os
from pathlib import Path
import socket
import tempfile
import json
import sys
import unittest

sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"services/phone"))
from PhoneReplyHostFixture import (ReplyHostFixture, MARKER, CONTEXT, THREAD,
    process_start_ticks, serve_packet, OPERATION)

class Tests(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory(prefix="postapollo-phone-reply-",dir="/tmp")
        self.root=Path(self.temp.name)
        marker=self.root/".reply-fixture"
        marker.write_text(MARKER)
        marker.chmod(0o600)
        self.host=ReplyHostFixture(self.root)
        self.a,self.b=socket.socketpair(socket.AF_UNIX,socket.SOCK_SEQPACKET)
        self.b.setsockopt(socket.SOL_SOCKET,socket.SO_PASSCRED,1)
        self.peer=(os.getpid(),os.getuid(),os.getgid(),process_start_ticks(os.getpid()))
    def tearDown(self):
        if self.host is not None:self.host.close()
        self.a.close();self.b.close();self.temp.cleanup()
    def call(self,op,**kwargs):
        self.a.send(json.dumps(dict(op=op,**kwargs)).encode())
        serve_packet(self.host,self.b,self.peer)
        return json.loads(self.a.recv(16384))
    def prepare(self):
        return self.call("prepare",context=CONTEXT,conversation=THREAD,body="Fictional reply only")
    def grant(self):
        self.assertTrue(self.host.grant_fixture(OPERATION,confirmed=True))
    def test_independent_send_grant_and_exact_confirmation(self):
        self.assertEqual(self.call("status")["state"],"AUTHORIZATION_REQUIRED")
        self.assertFalse(self.host.grant_fixture(OPERATION,confirmed=False))
        self.assertTrue(self.host.grant_fixture("messages.read",confirmed=True))
        self.assertEqual(self.prepare()["state"],"AUTHORIZATION_REQUIRED")
        self.assertEqual(self.call("grant",confirmed=True)["state"],"REFUSED")
        self.grant()
        self.assertEqual(self.call("status"),{"state":"FIXTURE_SEND_READY","productionAuthorized":False})
        self.assertEqual(self.call("prepare",context=CONTEXT,conversation="wrong",body="Fictional")["state"],"REFUSED_BEFORE_DISPATCH")
        self.assertEqual(self.host.source.calls,[])
    def test_exact_original_once_terminal_query_after_restart(self):
        self.grant();original=self.prepare();op=original["operationId"]
        self.assertEqual(self.prepare()["state"],"HOLD")
        self.assertEqual(self.call("dispatch",operationId=op)["state"],"PROVIDER_ACCEPTED")
        self.assertEqual(self.call("dispatch",operationId=op)["state"],"PROVIDER_ACCEPTED")
        self.assertEqual(len(self.host.source.calls),1)
        self.host.close();self.host=ReplyHostFixture(self.root)
        self.assertEqual(self.call("status")["state"],"AUTHORIZATION_REQUIRED")
        self.assertEqual(self.call("query",operationId=op)["state"],"PROVIDER_ACCEPTED")
        self.assertEqual(self.call("dispatch",operationId=op)["state"],"PROVIDER_ACCEPTED")
        self.assertEqual(self.host.source.calls,[])
        self.assertNotIn(b"Fictional reply only",(self.root/"reply.sqlite3").read_bytes())
    def test_revocation_generation_and_no_old_dispatch(self):
        self.grant();old=self.prepare()
        self.host.revoke_fixture();self.grant()
        self.assertEqual(self.call("dispatch",operationId=old["operationId"])["state"],"REFUSED_BEFORE_DISPATCH")
        self.assertEqual(self.host.source.calls,[])
        new=self.prepare()
        self.assertGreater(new["generation"],old["generation"])
    def test_uncertain_outcome_blocks_even_after_regrant_and_restart(self):
        self.grant();op=self.prepare()["operationId"]
        self.host.source.outcome="unknown"
        self.assertEqual(self.call("dispatch",operationId=op)["state"],"UNKNOWN")
        self.assertEqual(len(self.host.source.calls),1)
        self.host.revoke_fixture();self.grant()
        self.assertEqual(self.prepare()["state"],"HOLD")
        self.host.close();self.host=ReplyHostFixture(self.root);self.grant()
        self.assertEqual(self.call("query",operationId=op)["state"],"UNKNOWN")
        self.assertEqual(self.prepare()["state"],"HOLD")
        self.assertEqual(self.host.source.calls,[])
    def test_real_process_death_after_reservation(self):
        # Reopen in child, create explicit fixture approval, crash exactly at
        # provider call. Reservation must already be on disk.
        self.host.close();self.host=None
        pid=os.fork()
        if pid==0:
            h=ReplyHostFixture(self.root)
            h.grant_fixture(OPERATION,confirmed=True)
            op=h.prepare(CONTEXT,THREAD,"Fictional interrupted reply")["operationId"]
            h.source.send_direct=lambda *_: os._exit(73)
            h.dispatch(op)
            os._exit(74)
        _,status=os.waitpid(pid,0)
        self.assertEqual(os.waitstatus_to_exitcode(status),73)
        self.host=ReplyHostFixture(self.root);self.grant()
        self.assertEqual(self.host.db.execute("SELECT state FROM original").fetchall(),[("UNKNOWN",)])
        self.assertEqual(self.prepare()["state"],"HOLD")
    def test_kernel_sender_not_peer_pid(self):
        pid=os.fork()
        if pid==0:
            self.a.send(b'{"op":"status"}')
            os._exit(0)
        serve_packet(self.host,self.b,self.peer)
        self.assertEqual(json.loads(self.a.recv(16384))["state"],"CALLER_REFUSED")
        os.waitpid(pid,0)
    def test_prepared_not_dispatched_after_restart(self):
        self.grant();op=self.prepare()["operationId"]
        self.host.close();self.host=ReplyHostFixture(self.root);self.grant()
        self.assertEqual(self.call("dispatch",operationId=op)["state"],"REFUSED_BEFORE_DISPATCH")
        self.assertEqual(self.host.source.calls,[])
if __name__=="__main__":unittest.main()
