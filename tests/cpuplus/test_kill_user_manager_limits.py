"""Qualification of the current-user manager path, without desktop mutations."""
import contextlib
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest import mock
import uuid

sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"services/kill"))
import user_manager_limits as m
import existing_group_control as g
from resource_capability_probe import birth_identity, unified_membership


class ManagerTest(unittest.TestCase):
    def test_scope_name_and_path_bounds(self):
        self.assertTrue(m.unit_name("app-org.example-123.scope"))
        for name in ("user@1000.service","app.slice","app-x.socket","app-../x.scope","app-*.scope"):
            self.assertFalse(m.unit_name(name))
        self.assertTrue(m.user_app_path("/user.slice/user-1000.slice/user@1000.service/app.slice/app-a.scope",1000))
        self.assertFalse(m.user_app_path("/user.slice/user-1001.slice/user@1001.service/app.slice/app-a.scope",1000))
        self.assertFalse(m.user_app_path("/system.slice/app-a.service",1000))

    def test_exact_scalar_mapping_and_no_device_route(self):
        cpu=g.normalize_control("cpu")
        swap=g.normalize_control("swap")
        tasks=g.normalize_control("tasks")
        self.assertEqual(m.manager_value(cpu,{"quota":75000,"periodUs":100000}),750000)
        self.assertEqual(m.manager_value(cpu,{"quota":"max","periodUs":100000}),m.INFINITY)
        self.assertEqual(m.manager_value(swap,{"value":0,"deviceWitness":None}),0)
        self.assertEqual(m.manager_value(tasks,{"value":"max","deviceWitness":None}),m.INFINITY)
        with self.assertRaises(ValueError):
            m.manager_value(cpu,{"quota":1000,"periodUs":3001})
        with self.assertRaises(ValueError):
            m.manager_value(g.normalize_control("io","8:0"),{})

    def test_manager_verification_and_exact_runtime_call(self):
        w={"bus":":1.7","object":"/org/freedesktop/systemd1/unit/app_2dx_2escope",
           "unit":"app-x.scope"}
        control=g.normalize_control("cpu")
        value={"quota":75000,"periodUs":100000}
        with mock.patch.object(m,"property_of",side_effect=[750000,100000]):
            self.assertEqual(m.verify_value(w,control,value),750000)
        with mock.patch.object(m,"property_of",return_value=740000):
            with self.assertRaises(ValueError):
                m.verify_value(w,control,value)
        with mock.patch.object(m,"command",return_value=[]) as call:
            m.write(w,control,value)
            call.assert_called_once_with("call",w["bus"],w["object"],m.UNIT,"SetProperties",
                                         "ba(sv)","true","1","CPUQuotaPerSecUSec","t","750000")

    def test_invocation_and_manager_identity_are_observed(self):
        path="/user.slice/user-1000.slice/user@1000.service/app.slice/app-x.scope"
        obj="/org/freedesktop/systemd1/unit/app_2dx_2escope"
        with mock.patch.object(m.os,"geteuid",return_value=1000), \
             mock.patch.object(m,"owner",return_value=":1.7"), \
             mock.patch.object(m,"command",side_effect=[["o",obj],["ay","16"]+["1"]*16]), \
             mock.patch.object(m,"property_of",side_effect=["app-x.scope",True,"active",path,False]):
            self.assertEqual(m.resolve(123,path),{"route":"user-systemd","bus":":1.7","object":obj,
                "unit":"app-x.scope","invocation":"01"*16})
        with mock.patch.object(m.os,"geteuid",return_value=1000), \
             mock.patch.object(m,"owner",return_value=":1.7"), \
             mock.patch.object(m,"command",return_value=["o",obj]), \
             mock.patch.object(m,"property_of",side_effect=["app-x.scope",False]):
            with self.assertRaises(ValueError):
                m.resolve(123,path)

    def test_manager_route_reuses_group_pending_fence(self):
        target={"pid":123,"startTicks":456,"comm":"child"}
        scope={"path":"/delegated/app-x.scope","mountId":30,"device":"1","inode":"2","members":[target],
            "manager":{"route":"user-systemd","bus":":1.7",
                "object":"/org/freedesktop/systemd1/unit/app_2dx_2escope",
                "unit":"app-x.scope","invocation":"01"*16}}
        current={"quota":"max","periodUs":100000}
        desired={"quota":75000,"periodUs":100000}
        @contextlib.contextmanager
        def fake_group(t,c):
            yield 123,lambda:scope
        with tempfile.TemporaryDirectory() as tmp:
            journal=g.ExistingGroupJournal(tmp)
            with mock.patch.object(g,"group_for",side_effect=fake_group), \
                 mock.patch.object(g,"read_value",side_effect=[current,current,current,desired]), \
                 mock.patch.object(m,"write") as write, \
                 mock.patch.object(g,"write_cpu_max") as direct:
                plan=g.review(target,"cpu","apply",75000,journal=journal)
                self.assertEqual(plan["scope"]["manager"],scope["manager"])
                write.assert_not_called()
                def assert_pending(*args):
                    # Inspect the file without trying to reacquire the held lock.
                    import json
                    record=json.loads(next(Path(tmp).glob("*.json")).read_text())
                    self.assertIsNotNone(record["pending"])
                write.side_effect=assert_pending
                self.assertEqual(g.confirm(plan,journal)["state"],"applied")
                write.assert_called_once_with(scope["manager"],g.normalize_control("cpu"),desired)
                direct.assert_not_called()


def run(*args):
    cp=subprocess.run(args,check=True,capture_output=True,text=True,timeout=10)
    return cp.stdout.strip()


def witness():
    """Only a randomly named transient unit created and stopped by this test."""
    if os.geteuid()==0 or os.environ.get("POST_APOLLO_MANAGER_CI")!="DISPOSABLE_ONLY":
        raise RuntimeError("hosted unprivileged disposable witness required")
    name="app-post-apollo-kill-ci-"+uuid.uuid4().hex+".service"
    created=False
    try:
        run("/usr/bin/systemd-run","--user","--unit="+name,"--slice=app.slice",
            "--property=CPUQuota=100%","--property=CPUQuotaPeriodSec=100ms",
            "--property=MemorySwapMax=512M","--property=TasksMax=64",
            "--property=Restart=no","--property=Delegate=no","--property=RuntimeMaxSec=90",
            "/usr/bin/sleep","90")
        created=True
        pid=int(run("/usr/bin/systemctl","--user","show",name,"-p","MainPID","--value"))
        state,ident=birth_identity(pid)
        if state!="observed":
            raise RuntimeError("disposable unit PID not observed")
        comm,birth=ident
        target=dict(pid=pid,startTicks=birth,comm=comm)
        path=unified_membership(Path(f"/proc/{pid}/cgroup").read_text())
        if not m.user_app_path(path,os.geteuid()) or path.rsplit("/",1)[-1]!=name:
            raise RuntimeError("disposable unit path mismatch")
        with tempfile.TemporaryDirectory() as directory:
            journal=g.ExistingGroupJournal(directory)
            for kind,amount in (("cpu",75000),("swap",128),("tasks",16)):
                plan=g.review(target,kind,"apply",amount,journal=journal)
                if plan["scope"]["manager"]["unit"]!=name or plan["scope"]["members"]!=[target]:
                    raise RuntimeError("unexpected unit scope")
                if g.confirm(plan,journal)["state"]!="applied":
                    raise RuntimeError("manager apply failed")
                # New object recovers saved original; the group helper checks
                # both actual cgroup file values and manager property values.
                fresh=g.ExistingGroupJournal(directory)
                restore=g.review(target,kind,"restore",journal=fresh)
                if restore["original"]!=plan["original"] or restore["current"]!=plan["requested"]:
                    raise RuntimeError("manager custody mismatch")
                if g.confirm(restore,fresh)["state"]!="restored":
                    raise RuntimeError("manager restore failed")
                control=plan["control"]
                with g.group_for(target,control) as (fd,sample):
                    if sample()!=plan["scope"] or g.read_value(fd,control)!=plan["original"]:
                        raise RuntimeError("independent final readback mismatch")
                print("KILL_USER_MANAGER_"+kind.upper()+"_REAL_ROUNDTRIP",flush=True)
    finally:
        if created:
            run("/usr/bin/systemctl","--user","stop",name)


if __name__=="__main__":
    if sys.argv[1:]==["--disposable-user-unit"]:
        witness()
    else:
        unittest.main()
