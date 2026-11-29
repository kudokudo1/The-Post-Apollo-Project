"""Qualification of the current-user manager path, without desktop mutations."""
import contextlib
import json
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
import user_manager_io_limits as io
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


DISPOSABLE_PROGRAM = """
import json, os, sys, time
# Send readiness from the actual interpreter, not a transient systemd executor.
with open(sys.argv[1], "x", encoding="utf-8") as stream:
    json.dump({"pid": os.getpid(), "uid": os.getuid()}, stream)
    stream.flush()
time.sleep(90)
"""


def wait_for_disposable_exec(ready, expected_pid=None, timeout=10):
    deadline=time.monotonic()+timeout
    last="no readiness receipt"
    while time.monotonic()<deadline:
        try:
            receipt=json.loads(ready.read_text())
            pid=receipt["pid"]
            if type(pid) is not int or pid<=1 or receipt["uid"]!=os.getuid():
                raise RuntimeError("unexpected disposable receipt")
            if expected_pid is not None and pid!=expected_pid:
                raise RuntimeError("disposable MainPID does not match readiness receipt")
            state,ident=birth_identity(pid)
            last=f"PID {pid}: state={state}, identity={ident!r}"
            if state=="observed":
                # Compare the underlying executable inode, not a distro-specific
                # string spelling or process comm. All product checks still apply.
                if not os.path.samefile(f"/proc/{pid}/exe","/usr/bin/python3"):
                    raise RuntimeError("unexpected disposable executable: "+os.readlink(f"/proc/{pid}/exe"))
                for ns in ("user","pid","mnt","cgroup"):
                    if os.readlink(f"/proc/{pid}/ns/{ns}")!=os.readlink(f"/proc/self/ns/{ns}"):
                        raise RuntimeError("disposable target namespace differs: "+ns)
                return pid
        except (OSError,ValueError) as exc:
            last=f"{last}; {type(exc).__name__}: {exc}"
        time.sleep(0.05)
    raise RuntimeError("disposable process identity not ready: "+last)


def exercise_unit(name,pid,kind_label,device):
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

        # Start with a finite write cap and IOPS cap, but no read cap.
        # Apply both directions separately, then restore the exact row once.
        control=g.normalize_control("io",device)
        with g.group_for(target,control) as (fd,sample):
            scope=sample()
            original=g.read_value(fd,control)
            baseline=io.snapshot(scope["manager"],fd)
        if original["value"]!=dict(io.DEFAULT,wbps=64*1048576,riops=1000):
            raise RuntimeError("disposable bandwidth baseline differs: "+repr(original))
        read=g.review(target,"io","apply",32,"read",device,journal=journal)
        if g.confirm(read,journal)["state"]!="applied":
            raise RuntimeError("manager bandwidth read apply failed")
        write=g.review(target,"io","apply",48,"write",device,journal=journal)
        if g.confirm(write,journal)["state"]!="applied":
            raise RuntimeError("manager bandwidth write apply failed")
        expected=dict(original["value"],rbps=32*1048576,wbps=48*1048576)
        with g.group_for(target,control) as (fd,sample):
            if g.read_value(fd,control)["value"]!=expected or sample()!=scope:
                raise RuntimeError("manager bandwidth kernel readback differs")
        fresh=g.ExistingGroupJournal(directory)
        restore=g.review(target,"io","restore",device=device,journal=fresh)
        if restore["original"]!=original or restore["current"]["value"]!=expected:
            raise RuntimeError("manager bandwidth saved original differs")
        if g.confirm(restore,fresh)["state"]!="restored":
            raise RuntimeError("manager bandwidth restore failed")
        with g.group_for(target,control) as (fd,sample):
            if sample()!=scope or g.read_value(fd,control)!=original or io.snapshot(scope["manager"],fd)!=baseline:
                raise RuntimeError("full manager bandwidth restoration differs")
        print("KILL_USER_MANAGER_"+kind_label+"_IO_REAL_ROUNDTRIP",flush=True)


def choose_test_device():
    for candidate in sorted(Path("/sys/dev/block").iterdir()):
        try:
            path,witness=io.canonical_node(candidate.name)
            if "/virtual/" not in witness["path"]:
                return candidate.name,path
        except (OSError,ValueError):
            continue
    raise RuntimeError("no canonical whole block node for disposable manager witness")


def witness(scope=False):
    """Only randomly named transient units created and stopped by this test."""
    if os.geteuid()==0 or os.environ.get("POST_APOLLO_MANAGER_CI")!="DISPOSABLE_ONLY":
        raise RuntimeError("hosted unprivileged disposable witness required")
    name="app-post-apollo-kill-ci-"+uuid.uuid4().hex+(".scope" if scope else ".service")
    child=None
    created=False
    receipt_dir=tempfile.TemporaryDirectory(prefix="kill-manager-witness-")
    ready=Path(receipt_dir.name)/"ready.json"
    payload=["/usr/bin/python3","-B","-c",DISPOSABLE_PROGRAM,str(ready)]
    device,node=choose_test_device()
    properties=disposable_properties()+["--property=IOAccounting=yes",
        "--property=IOWriteBandwidthMax="+node+" 67108864",
        "--property=IOReadIOPSMax="+node+" 1000"]
    try:
        if scope:
            child=subprocess.Popen(["/usr/bin/systemd-run","--user","--scope","--unit="+name,
                 *properties,*payload],
                 stdout=subprocess.DEVNULL,stderr=subprocess.PIPE,text=True)
            created=True
            pid=wait_for_disposable_exec(ready)
        else:
            run("/usr/bin/systemd-run","--user","--unit="+name,*properties,
                "--property=Type=exec","--property=Restart=no",*payload)
            created=True
            main_pid=int(run("/usr/bin/systemctl","--user","show",name,"-p","MainPID","--value"))
            pid=wait_for_disposable_exec(ready,main_pid)
        # Confirm the named temporary unit contains exactly the ready process
        # before any review. The production helper verifies membership again.
        path=run("/usr/bin/systemctl","--user","show",name,"-p","ControlGroup","--value")
        if not m.user_app_path(path,os.geteuid()) or path.rsplit("/",1)[-1]!=name:
            raise RuntimeError("disposable manager path mismatch: "+path)
        pids=(Path("/sys/fs/cgroup")/path.lstrip("/")/"cgroup.procs").read_text().split()
        if pids!=[str(pid)]:
            raise RuntimeError("unexpected disposable membership: "+repr(pids))
        exercise_unit(name,pid,"SCOPE" if scope else "SERVICE",device)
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
            receipt_dir.cleanup()


if __name__=="__main__":
    if sys.argv[1:]==["--disposable-user-unit"]:
        witness()
    elif sys.argv[1:]==["--disposable-user-scope"]:
        witness(scope=True)
    else:
        unittest.main()
