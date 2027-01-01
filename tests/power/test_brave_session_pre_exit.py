#!/usr/bin/env python3
"""Actual Linux private child/pidfd/socket tests; no real browser or power."""
import os
from pathlib import Path
import socket
import subprocess
import sys
import tempfile
import threading
import unittest
import uuid
from unittest.mock import patch

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"scripts/power"))
import brave_session_owner as owner
import session_pre_exit as power

SESSION="a"*64
DIGEST="b"*64
EXE=Path(sys.executable).resolve()


def child(code=0,ignore=False):
    action="lambda *a: None" if ignore else f"lambda *a: sys.exit({code})"
    p=subprocess.Popen([str(EXE),"-c",f"import signal,sys,time;signal.signal(signal.SIGTERM,{action});print('READY',flush=True);time.sleep(30)"],
                       stdout=subprocess.PIPE)
    assert p.stdout.readline()==b"READY\n"
    return p


def scope(p):
    return {"session":SESSION,"digest":DIGEST,"pid":p.pid,"count":2,"app_count":2}


def request():
    return {"version":1,"action":"session-ending","session":SESSION,"digest":DIGEST,
            "count":2,"nonce":str(uuid.uuid4())}


class TestOrderedOwner(unittest.TestCase):
    def test_projection_never_reads_names_or_tabs(self):
        class Row(dict):
            def get(self,key,*args):
                if key in ("name","title","url","tabs","argv","profile"):raise AssertionError(key)
                return super().get(key,*args)
        tree=Row(nodes=[Row(app_id="brave-browser",shell="xdg_shell",pid=41,
                            post_apollo_durable_window_identity="c"*32,
                            title="PRIVATE")])
        self.assertEqual(owner.scoped_windows(tree),[(41,"c"*32)])

    def test_order_and_legacy(self):
        calls=[]
        def k(n):return lambda: calls.append("kitty") or n
        def b(n):return lambda: calls.append("brave") or n
        self.assertEqual(power.coordinated(kitty=k(1),brave=b(0)),21)
        self.assertEqual(calls,["kitty"]);calls.clear()
        self.assertEqual(power.coordinated(kitty=k(0),brave=b(22)),22)
        self.assertEqual(calls,["kitty","brave"]);calls.clear()
        self.assertEqual(power.coordinated(kitty=k(10),brave=b(10)),10)
        self.assertEqual(power.coordinated(kitty=k(0),brave=b(0)),0)
        with patch.dict(os.environ,{"SWAYPX_TIMEW_XX_IDENTITY":"0"}):
            self.assertEqual(power.brave_end(scope=lambda: self.fail("unmanaged must not inspect")),10)
        with tempfile.TemporaryDirectory() as t,patch.dict(os.environ,{"SWAYPX_TIMEW_XX_IDENTITY":"1"}):
            absent=Path(t)/"absent"
            self.assertEqual(power.brave_end(scope=lambda:{"count":0},runtime=lambda:absent,
                                           trial_adapter=lambda:self.fail("no native scope must not inspect executable")),10)
            absent.mkdir(mode=0o700)
            self.assertEqual(power.brave_end(scope=lambda:{"count":0},runtime=lambda:absent),22)

    def test_exact_child_cancel_reject_and_clean_exit(self):
        p=child()
        end=owner.SessionEnd(p,EXE,session=SESSION,scope=lambda:scope(p))
        try:
            self.assertEqual(end.end(dict(request(),digest="d"*64))["status"],"refused")
            self.assertEqual(end.end(request(),still_requested=lambda:False)["status"],"canceled")
            self.assertIsNone(p.poll());self.assertFalse(end.attempted)
            result=end.end(request())
            self.assertEqual(result["status"],"clean-child-exit");self.assertEqual(p.returncode,0)
            self.assertEqual(end.end(request())["status"],"refused")
        finally:
            end.close()
            if p.poll() is None:p.kill();p.wait()
            p.stdout.close()

    def test_nonzero_and_timeout_are_not_clean_or_retried(self):
        for code,ignore in ((7,False),(0,True)):
            p=child(code,ignore)
            end=owner.SessionEnd(p,EXE,session=SESSION,scope=lambda:scope(p))
            try:
                with patch.object(owner,"END_TIMEOUT",.2):
                    result=end.end(request())
                self.assertEqual(result["status"],"uncertain" if ignore else "unclean")
                self.assertTrue(end.attempted)
                self.assertEqual(end.end(request())["status"],"refused")
                if ignore:self.assertIsNone(p.poll())
                else:self.assertEqual(p.returncode,7)
            finally:
                end.close()
                if p.poll() is None:p.kill();p.wait()
                p.stdout.close()

    def test_real_peer_and_exact_child_receipt(self):
        p=child()
        sibling=child()
        end=owner.SessionEnd(p,EXE,session=SESSION,scope=lambda:scope(p))
        try:
            with tempfile.TemporaryDirectory() as t,patch.dict(os.environ,{"SWAYPX_TIMEW_XX_IDENTITY":"1"}):
                runtime=Path(t);endpoint=runtime/"owner.sock"
                srv=socket.socket(socket.AF_UNIX,socket.SOCK_STREAM)
                srv.bind(str(endpoint));os.chmod(endpoint,0o600);srv.listen(1);srv.settimeout(5)
                owner.publish_owner(runtime,endpoint,end)
                # Stale/foreign native PID must be refused before even
                # dispatching to this supervisor. Neither child affected.
                self.assertEqual(power.brave_end(scope=lambda:scope(sibling),trial_adapter=lambda:EXE,
                                                 runtime=lambda:runtime),22)
                self.assertIsNone(p.poll());self.assertIsNone(sibling.poll())
                errors=[]
                def server():
                    try:
                        conn,_=srv.accept()
                        with conn:owner.send(conn,end.end(owner.message(conn),still_requested=lambda:owner.connected(conn)))
                    except BaseException as e:errors.append(e)
                thread=threading.Thread(target=server);thread.start()
                result=power.brave_end(scope=lambda:scope(p),trial_adapter=lambda:EXE,runtime=lambda:runtime)
                thread.join(timeout=7)
                srv.close()
                self.assertFalse(thread.is_alive());self.assertFalse(errors,errors)
                self.assertEqual(result,0);self.assertEqual(p.returncode,0)
                self.assertIsNone(sibling.poll())
        finally:
            end.close()
            for c in (p,sibling):
                if c.poll() is None:c.kill();c.wait()
                c.stdout.close()


if __name__=="__main__":unittest.main()
