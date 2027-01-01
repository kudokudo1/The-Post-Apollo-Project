#!/usr/bin/env python3
import importlib.util
import json
from pathlib import Path
import subprocess
import unittest
from unittest.mock import patch

ROOT=Path(__file__).resolve().parents[2]
SPEC=importlib.util.spec_from_file_location("support_probe",ROOT/"scripts/system/app_support_health_probe.py")
P=importlib.util.module_from_spec(SPEC);SPEC.loader.exec_module(P)
NOW=1_800_000_000_000
INV="1"*32
LEAF="/org/freedesktop/portal/desktop/request/1_2279/PRIVATE_TOKEN"
OTHER="/org/freedesktop/portal/desktop/request/1_99/OTHER_TOKEN"

def unit(pid=1247043,inv=INV,start=100):
    return ("LoadState=loaded\nActiveState=active\nSubState=running\n"
            f"MainPID={pid}\nInvocationID={inv}\nExecMainStartTimestampMonotonic={start}\n")
def journal(pid=1247043,inv=INV,age=30,mono=200):
    return json.dumps({"__REALTIME_TIMESTAMP":str((NOW-age*1000)*1000),
        "__MONOTONIC_TIMESTAMP":str(mono),"_PID":str(pid),"_SYSTEMD_INVOCATION_ID":inv})
class Fake:
    def __init__(self, logs=None, first=(LEAF,),latest=None,after=None,exe="/usr/lib/chatgpt/ChatGPT"):
        self.logs=logs if logs is not None else "\n".join((journal(),journal(age=20),journal(age=999),journal(inv="2"*32),journal(pid=5),journal(mono=20)))
        self.first=first;self.latest=first if latest is None else latest;self.after=after or unit()
        self.exe=exe;self.calls=[];self.units=0;self.trees=0
    def run(self,argv,deadline):
        self.calls.append(tuple(argv))
        if argv==list(P.UNIT):
            self.units+=1;return unit() if self.units==1 else self.after
        if argv[0]=="/usr/bin/journalctl":
            assert "--user-unit=xdg-desktop-portal-gtk.service" in argv
            assert "--grep=Timeout was reached" in argv
            assert not any("MESSAGE" in x for x in argv if x.startswith("--output-fields"))
            return self.logs
        assert argv[:len(P.BUS)]==list(P.BUS),argv
        if "NameHasOwner" in argv:
            assert argv[-1]==P.DESKTOP;return "b true\n"
        if "tree" in argv:
            assert argv[-1]==P.DESKTOP and "--list" in argv
            self.trees+=1
            return "\n".join(("/org/freedesktop/portal/desktop",)+(self.first if self.trees==1 else self.latest))
        if "GetConnectionUnixProcessID" in argv:
            return "u 1264390\n" if argv[-1]==":1.2279" else "u 1264391\n"
        raise AssertionError(argv)
    def process(self,pid):
        return (500,self.exe) if pid==1264390 else (600,"/home/private/sensitive.exe")
    def observe(self):
        out=P.observe(self.run,self.process,NOW)
        raw=json.dumps(out)
        for secret in ("PRIVATE_TOKEN","OTHER_TOKEN",":1.2279","/proc/","/usr/lib/chatgpt/ChatGPT","/home/private","InvocationID",INV):
            assert secret not in raw,raw
        assert not any("restart" in cmd or "kill" in cmd or "start" in cmd for cmd in self.calls)
        return out

class SupportProbe(unittest.TestCase):
    def test_actual_current_invocation_and_pending_owner(self):
        f=Fake(first=(LEAF,OTHER));o=f.observe()
        self.assertEqual(o["state"],"observed")
        self.assertEqual(o["servicePid"],1247043)
        self.assertEqual(o["recentTimeouts"],2)
        self.assertEqual(o["pendingRequests"],2)
        self.assertEqual(o["verifiedOwnerRequests"],2)
        self.assertEqual(o["apps"],[{"id":"chatgpt","label":"ChatGPT","requests":1}])
    def test_stale_other_invocation_or_reused_pid_not_counted(self):
        o=Fake(logs="\n".join((journal(age=301),journal(inv="2"*32),journal(mono=10),journal(pid=1)))).observe()
        self.assertEqual(o["recentTimeouts"],0)
    def test_vanished_and_unknown_owner_not_invented(self):
        self.assertEqual(Fake(latest=()).observe()["pendingRequests"],0)
        o=Fake(exe="/home/private/sensitive.exe").observe()
        self.assertEqual(o["verifiedOwnerRequests"],1);self.assertEqual(o["apps"],[])
        f=Fake();f.process=lambda pid:None;o=f.observe()
        self.assertEqual(o["verifiedOwnerRequests"],0);self.assertEqual(o["pendingRequests"],1)
    def test_service_replaced_or_unavailable(self):
        self.assertEqual(Fake(after=unit(1247999,"3"*32)).observe()["reason"],"observation-changed")
        self.assertEqual(P.observe(lambda argv,deadline:None,now_ms=NOW)["reason"],"service-not-active")
    def test_no_match_vs_denial(self):
        argv=["/usr/bin/journalctl","--grep=Timeout was reached"]
        with patch.object(P.subprocess,"run",return_value=subprocess.CompletedProcess(argv,1,"-- No entries --\n","")):
            self.assertEqual(P.run_read(argv,P.time.monotonic()+1),"")
        with patch.object(P.subprocess,"run",return_value=subprocess.CompletedProcess(argv,1,"-- No entries --\n","Permission denied")):
            self.assertIsNone(P.run_read(argv,P.time.monotonic()+1))
    def test_corrupt_or_excessive_evidence_never_becomes_zero(self):
        self.assertIsNone(P.timeout_count("not-json",(1247043,INV,100),NOW))
        self.assertIsNone(P.pending_paths("\n".join(["/org/freedesktop/portal/desktop"]+[f"/org/freedesktop/portal/desktop/request/1_1/leaf{i}" for i in range(257)])))
        self.assertIsNone(P.pending_paths("partial reply"))
        self.assertEqual(P.pending_paths("/org/freedesktop/portal/desktop\n/org/freedesktop/portal/desktop/request/1_2279\n/org/freedesktop/portal/desktop/request"),{})
    def test_source_policy_and_producer(self):
        subprocess.run(["node",str(ROOT/"tests/notifications/test_app_support_health.cjs")],check=True)
if __name__=="__main__":unittest.main()
