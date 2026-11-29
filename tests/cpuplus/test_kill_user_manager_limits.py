"""Qualification of the current-user manager path, without desktop mutations."""
import contextlib
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time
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

    def test_public_bus_command_is_pinned_and_nonactivating(self):
        from types import SimpleNamespace
        import stat
        runtime=SimpleNamespace(st_mode=stat.S_IFDIR|0o700,st_uid=1000)
        socket=SimpleNamespace(st_mode=stat.S_IFSOCK|0o600,st_uid=1000)
        result=SimpleNamespace(returncode=0,stdout='s ":1.7"\n',stderr="")
        with mock.patch.object(m.os,"geteuid",return_value=1000), \
             mock.patch.object(m.os,"getuid",return_value=1000), \
             mock.patch.object(m.os,"stat",side_effect=[runtime,socket]), \
             mock.patch.object(m.subprocess,"run",return_value=result) as run:
            self.assertEqual(m.owner(),":1.7")
            args=run.call_args.args[0]
            self.assertIn("--address=unix:path=/run/user/1000/bus",args)
            self.assertIn("--auto-start=no",args)
            self.assertIn("--allow-interactive-authorization=no",args)
            self.assertEqual(args[-2:],["s",m.BUS])
            self.assertEqual(run.call_args.kwargs["timeout"],2)

    def test_bus_failure_preserves_bounded_diagnostic_and_refuses(self):
        from types import SimpleNamespace
        import stat
        runtime=SimpleNamespace(st_mode=stat.S_IFDIR|0o700,st_uid=1000)
        socket=SimpleNamespace(st_mode=stat.S_IFSOCK|0o600,st_uid=1000)
        result=SimpleNamespace(returncode=1,stdout="",stderr="Call failed: NameHasNoOwner\n"+"x"*500)
        with mock.patch.object(m.os,"geteuid",return_value=1000), \
             mock.patch.object(m.os,"getuid",return_value=1000), \
             mock.patch.object(m.os,"stat",side_effect=[runtime,socket]), \
             mock.patch.object(m.subprocess,"run",return_value=result) as run:
            with self.assertRaisesRegex(ValueError,"NameHasNoOwner") as refusal:
                m.owner()
            self.assertLess(len(str(refusal.exception)),360)
            run.assert_called_once()
        with mock.patch.object(m.os,"geteuid",return_value=1000), \
             mock.patch.object(m.os,"getuid",return_value=1000), \
             mock.patch.object(m.os,"stat",side_effect=[runtime,SimpleNamespace(st_mode=stat.S_IFREG,st_uid=1000)]), \
             mock.patch.object(m.subprocess,"run") as run:
            with self.assertRaises(ValueError):
                m.owner()
            run.assert_not_called()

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


def disposable_properties():
    return ["--slice=app.slice","--property=CPUQuota=100%",
            "--property=CPUQuotaPeriodSec=100ms","--property=MemorySwapMax=512M",
            "--property=TasksMax=64","--property=Delegate=no","--property=RuntimeMaxSec=90"]


def wait_for_disposable_exec(pid, timeout=5):
    # Type=simple can publish MainPID before exec; namespace links may be
    # unreadable while systemd's executor is still setting up credentials.
    # Only fixture readiness is retried. Product membership checks are unchanged.
    deadline=time.monotonic()+timeout
    last="process has not executed sleep"
    while time.monotonic()<deadline:
        try:
            state, ident=birth_identity(pid)
            if state=="observed" and ident[0]=="sleep":
                exe=os.readlink(f"/proc/{pid}/exe")
                if exe=="/usr/bin/sleep":
                    for ns in ("user","pid","mnt","cgroup"):
                        if os.readlink(f"/proc/{pid}/ns/{ns}")!=os.readlink(f"/proc/self/ns/{ns}"):
                            raise RuntimeError("disposable target namespace differs: "+ns)
                    return
        except OSError as exc:
            last=str(exc)
        time.sleep(0.05)
    raise RuntimeError("disposable process identity not ready: "+last)


def exercise_unit(name,pid,kind_label):
    wait_for_disposable_exec(pid)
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
            if plan["scope"]["manager"]["unit"]!=name or target not in plan["scope"]["members"]:
                raise RuntimeError("unexpected unit scope")
            if g.confirm(plan,journal)["state"]!="applied":
                raise RuntimeError("manager apply failed")
            # Reopen custody and read manager properties plus kernel files.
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
            print("KILL_USER_MANAGER_"+kind_label+"_"+kind.upper()+"_REAL_ROUNDTRIP",flush=True)


def witness(scope=False):
    """Only randomly named transient units created and stopped by this test."""
    if os.geteuid()==0 or os.environ.get("POST_APOLLO_MANAGER_CI")!="DISPOSABLE_ONLY":
        raise RuntimeError("hosted unprivileged disposable witness required")
    name="app-post-apollo-kill-ci-"+uuid.uuid4().hex+(".scope" if scope else ".service")
    child=None
    created=False
    try:
        if scope:
            # CI invokes this harness from another transient user service, so
            # scope creation does not migrate any unrelated runner process.
            child=subprocess.Popen(["/usr/bin/systemd-run","--user","--scope","--unit="+name,
                 *disposable_properties(),"/usr/bin/sleep","90"],
                 stdout=subprocess.DEVNULL,stderr=subprocess.PIPE,text=True)
            pid=None
            deadline=time.monotonic()+10
            while time.monotonic()<deadline and child.poll() is None:
                try:
                    path=run("/usr/bin/systemctl","--user","show",name,"-p","ControlGroup","--value")
                    if path and m.user_app_path(path,os.geteuid()) and path.rsplit("/",1)[-1]==name:
                        created=True
                        pids=(Path("/sys/fs/cgroup")/path.lstrip("/")/"cgroup.procs").read_text().split()
                        sleeping=[int(p) for p in pids if birth_identity(int(p))[0]=="observed"
                                  and birth_identity(int(p))[1][0]=="sleep"]
                        if len(sleeping)==1:
                            pid=sleeping[0]
                            break
                except (OSError,ValueError,subprocess.SubprocessError):
                    pass
                time.sleep(0.1)
            if pid is None:
                raise RuntimeError("disposable scope did not start")
        else:
            run("/usr/bin/systemd-run","--user","--unit="+name,*disposable_properties(),
                "--property=Type=exec","--property=Restart=no","/usr/bin/sleep","90")
            created=True
            pid=int(run("/usr/bin/systemctl","--user","show",name,"-p","MainPID","--value"))
        exercise_unit(name,pid,"SCOPE" if scope else "SERVICE")
    finally:
        try:
            if created:
                run("/usr/bin/systemctl","--user","stop",name)
        finally:
            if child is not None:
                if child.poll() is None:
                    child.terminate()
                try:
                    child.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    child.kill()
                    child.wait(timeout=5)
                child.stderr.close()


if __name__=="__main__":
    if sys.argv[1:]==["--disposable-user-unit"]:
        witness()
    elif sys.argv[1:]==["--disposable-user-scope"]:
        witness(scope=True)
    else:
        unittest.main()
