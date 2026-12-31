"""Synthetic real session lifecycle receipts; never touch live clock or NTP."""
import importlib.util
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch
ROOT=Path(__file__).resolve().parents[2]
spec=importlib.util.spec_from_file_location("timehost", ROOT/"services/time/TimeHostControl.py")
host=importlib.util.module_from_spec(spec);spec.loader.exec_module(host)

def response(stdout="", code=0):
    return subprocess.CompletedProcess([],code,stdout,"")

class LoginSync(unittest.TestCase):
    def setUp(self):
        self.runtime=tempfile.TemporaryDirectory()
        self.addCleanup(self.runtime.cleanup)
        self.ident="a"*64
        self.calls=[]
        self.ntp={"NTP":"no"}
        self.service="inactive"
        self.burst_code=0
        self.patches=[patch.object(host,"login_identity",side_effect=lambda:self.ident),
                      patch.object(host,"login_runtime_directory",return_value=self.runtime.name),
                      patch.object(host,"system_properties",side_effect=lambda:self.ntp),
                      patch.object(host.os.path,"isfile",return_value=True),
                      patch.object(host.subprocess,"run",side_effect=self.command),
                      patch.object(host,"resync",return_value=host.result("completed","SYNTHETIC CORRECTION"))]
        for p in self.patches:p.start();self.addCleanup(p.stop)
    def command(self,args,**kw):
        self.calls.append(args)
        if args==["systemctl","is-active","chronyd.service"]:return response(self.service,0 if self.service=="active" else 3)
        if args==[host.CHRONYC,"burst","4/4"]:return response(code=self.burst_code)
        if args==["timedatectl","set-ntp","true"]:self.ntp={"NTP":"yes"};return response()
        raise AssertionError(args)
    def test_default_off_claim_prevents_reload_after_toggle(self):
        self.assertEqual(host.login_sync(False)["status"],"off")
        self.assertEqual(host.login_sync(True)["status"],"handled")
        self.assertEqual(self.calls,[])
        self.ident="b"*64
        self.assertEqual(host.login_sync(True)["status"],"auth-required")
    def test_active_daemon_requests_real_command_once(self):
        self.service="active"
        self.assertEqual(host.login_sync(True)["status"],"requested")
        self.assertEqual(host.login_sync(True)["status"],"handled")
        self.assertEqual(self.calls.count([host.CHRONYC,"burst","4/4"]),1)
        host.resync.assert_not_called()
    def test_managed_ntp_does_not_prompt_if_burst_refused(self):
        self.service="active";self.burst_code=1;self.ntp={"NTP":"yes"}
        self.assertEqual(host.login_sync(True)["status"],"service-managed")
        self.assertEqual(host.login_resync()["status"],"unavailable")
        host.resync.assert_not_called()
    def test_inactive_requires_visible_auth_receipt_exact_once(self):
        self.assertEqual(host.login_sync(True)["status"],"auth-required")
        host.resync.assert_not_called()
        self.assertEqual(host.login_sync(True)["status"],"handled")
        self.assertEqual(host.login_resync()["status"],"completed")
        self.assertEqual(host.login_resync()["status"],"unavailable")
        host.resync.assert_called_once()
    def test_locked_or_new_session_refuses_stale_authorization(self):
        self.assertEqual(host.login_sync(True)["status"],"auth-required")
        self.ident=None
        self.assertEqual(host.login_resync()["status"],"unavailable")
        self.ident="b"*64
        self.assertEqual(host.login_resync()["status"],"unavailable")
        host.resync.assert_not_called()
    def test_unknown_service_and_explicit_enable(self):
        self.service="unknown"
        self.assertEqual(host.login_sync(True)["status"],"unavailable")
        self.assertNotIn(["timedatectl","set-ntp","true"],self.calls)
        self.assertEqual(host.enable_system_ntp()["status"],"completed")
        self.assertEqual(host.enable_system_ntp()["status"],"unchanged")
        self.assertEqual(self.calls.count(["timedatectl","set-ntp","true"]),1)

class SessionPolicy(unittest.TestCase):
    def test_requires_exact_active_local_unlocked_graphical_session(self):
        d={"Id":"3","User":str(host.os.getuid()),"Type":"wayland","Class":"user","Active":"yes","Remote":"no","LockedHint":"no","State":"active","TimestampMonotonic":"123"}
        with patch.dict(host.os.environ,{"XDG_SESSION_ID":"3"}):
            def run(props):
                with patch.object(host.subprocess,"run",return_value=response("\n".join(k+"="+v for k,v in props.items()))):
                    return host.login_identity()
            good=run(d);self.assertIsNotNone(good)
            self.assertEqual(good,run(d))
            self.assertNotEqual(good,run(dict(d,TimestampMonotonic="124")))
            for key,value in [("LockedHint","yes"),("Active","no"),("Remote","yes"),("User","-1"),("Type","tty"),("State","closing")]:
                self.assertIsNone(run(dict(d,**{key:value})),key)

if __name__=="__main__":unittest.main()
