"""Actual kernel-origin private seqpacket; no installed host or grant."""
import json
import os
from pathlib import Path
import socket
import sys
import unittest

ROOT=Path(__file__).resolve().parents[2]
for directory in (ROOT, ROOT/"services/phone", ROOT/"services/connections/phone"):
    sys.path.insert(0,str(directory))
from PhoneNativeRelaySession import PrivateRelaySession, RelayRefused, SCHEMA, _canonical
from PhoneNotificationBinding import SCHEMA as BINDING_SCHEMA

REQ=dict(schema=SCHEMA,kind="REQUEST",requestId="1"*32, notificationId=42,
         token="2"*64,profile="11111111-1111-4111-8111-111111111111",
         providerOwner=":1.3",serverOwner=":1.4")
CHALLENGE="3"*64

class Tests(unittest.TestCase):
    def setUp(self):
        self.a,self.b=socket.socketpair(socket.AF_UNIX,socket.SOCK_SEQPACKET)
        self.addCleanup(self.a.close);self.addCleanup(self.b.close)
        self.a.settimeout(2);self.b.settimeout(2)
        self.a.setsockopt(socket.SOL_SOCKET,socket.SO_PASSCRED,1)
        self.host=PrivateRelaySession(self.a);self.addCleanup(self.host.close)

    def stage(self):
        self.b.send(_canonical(REQ))
        req=self.host.read_request()
        self.assertEqual(req.notification_id,42)
        self.assertEqual(self.host.kernel_peer,(os.getpid(),os.getuid(),os.getgid()))
        self.host.send_challenge(CHALLENGE)
        challenge=json.loads(self.b.recv(1024))
        self.assertEqual(challenge["challenge"],CHALLENGE)

    def outcome(self,**edits):
        value=dict(schema=BINDING_SCHEMA,notificationId=42,token=REQ["token"],
                   challenge=CHALLENGE,profile=REQ["profile"],incomingHandle="fixture-handle")
        value.update(edits)
        return _canonical(dict(schema=SCHEMA,requestId=REQ["requestId"],kind="OUTCOME",
                               state="BINDING_OBSERVED",bindingJson=json.dumps(value)))

    def test_actual_binding_and_once(self):
        self.stage();self.b.send(self.outcome())
        value=self.host.read_binding()
        self.assertEqual(value.incoming_handle,"fixture-handle")
        with self.assertRaises(RelayRefused):self.host.read_binding()

    def test_wrong_challenge_refused_and_no_retry(self):
        self.stage();self.b.send(self.outcome(challenge="4"*64))
        with self.assertRaises(RelayRefused):self.host.read_binding()
        with self.assertRaises(RelayRefused):self.host.read_binding()

    def test_refusal_has_no_payload(self):
        self.stage();self.b.send(_canonical(dict(schema=SCHEMA,requestId=REQ["requestId"],
                                                 kind="OUTCOME",state="REFUSED")))
        self.assertIsNone(self.host.read_binding())

    def test_same_uid_inherited_socket_peer_refused(self):
        child=os.fork()
        if child==0:
            try:self.b.send(_canonical(REQ))
            finally:os._exit(0)
        try:
            with self.assertRaises(RelayRefused):self.host.read_request()
        finally:os.waitpid(child,0)

    def test_unexpected_fd_is_closed(self):
        import array
        fd=os.open("/dev/null",os.O_RDONLY)
        before=len(os.listdir("/proc/self/fd"))
        try:
            self.b.sendmsg([_canonical(REQ)],[(socket.SOL_SOCKET,socket.SCM_RIGHTS,array.array("i",[fd]))])
            with self.assertRaises(RelayRefused):self.host.read_request()
            self.assertEqual(len(os.listdir("/proc/self/fd")),before)
        finally:os.close(fd)

if __name__=="__main__":unittest.main(verbosity=2)
