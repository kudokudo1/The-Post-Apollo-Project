"""Test only: exercise freshly created cgroup leaf, not existing applications."""
import os
import json
from pathlib import Path
import subprocess
import sys
import unittest
from threading import Lock
import tempfile
from unittest import mock

sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"services/kill"))
import owned_cpu_quota as q
import owned_group_limits as limits_backend
from group_quota_journal import QuotaJournal
from resource_capability_probe import (
    birth_identity, cpu_max_value, group_fd_read, group_members,
    group_mount, open_group, unified_membership,
)


class ContractTest(unittest.TestCase):
    def lease(self):
        # Only fake controller writes in these deterministic fault tests.
        obj=object.__new__(q.OwnedCpuQuotaLeaf)
        obj.fd=123
        obj.target=(123,456,"child")
        obj.original={"quota":"max","periodUs":100000}
        obj.current=dict(obj.original)
        obj.phase="observed"
        obj.operation_lock=Lock()
        tmp=tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        obj.journal=QuotaJournal(tmp.name)
        obj.group=dict(name="post-apollo-quota-"+"a"*32,mountId=30,device="1",inode="2")
        obj.journal.bind(obj.group,obj.target,obj.original)
        return obj

    def test_quota_bounds(self):
        self.assertEqual(q.quota_request("max",100000),{"quota":"max","periodUs":100000})
        self.assertEqual(q.quota_request(75000,100000),{"quota":75000,"periodUs":100000})
        for quota in (True,0,-1,999,25600001,1.5,"75","MAX"):
            with self.assertRaises(ValueError):
                q.quota_request(quota,100000)
        for period in (True,0,999,1000001):
            with self.assertRaises(ValueError):
                q.quota_request("max",period)

    def test_apply_and_exact_restore(self):
        lease=self.lease()
        original=dict(lease.original)
        desired={"quota":75000,"periodUs":100000}
        with mock.patch.object(lease,"snapshot",side_effect=[original,original,desired,desired,desired,original]), \
             mock.patch.object(q,"write_cpu_max") as write:
            self.assertEqual(lease.change("apply",original,75000),desired)
            self.assertEqual(lease.phase,"managed")
            self.assertEqual(lease.change("restore",desired),original)
            self.assertEqual(lease.phase,"observed")
        self.assertEqual(write.call_args_list,[mock.call(123,desired),mock.call(123,original)])
        self.assertEqual(lease.journal.inspect(lease.group)["phase"],"observed")

    def test_stale_review_never_writes(self):
        lease=self.lease()
        with mock.patch.object(q,"write_cpu_max") as write:
            with self.assertRaises(ValueError):
                lease.change("apply",{"quota":1000,"periodUs":100000},75000)
            with self.assertRaises(ValueError):
                lease.change("restore",lease.current)
            write.assert_not_called()

    def test_drift_and_read_failure_quarantine(self):
        for result in ({"quota":80000,"periodUs":100000},ValueError("membership changed")):
            lease=self.lease()
            with mock.patch.object(lease,"snapshot",side_effect=[result]), \
                 mock.patch.object(q,"write_cpu_max") as write:
                with self.assertRaises(ValueError):
                    lease.change("apply",lease.current,75000)
                self.assertEqual(lease.phase,"unknown")
                with self.assertRaises(ValueError):
                    lease.change("apply",lease.current,75000)
                write.assert_not_called()

    def test_write_failure_and_readback_mismatch_never_retry(self):
        for error in (OSError("write refused"),None):
            lease=self.lease()
            with mock.patch.object(lease,"snapshot",side_effect=[lease.current,lease.current,lease.current]), \
                 mock.patch.object(q,"write_cpu_max",side_effect=error) as write:
                with self.assertRaises((OSError,ValueError)):
                    lease.change("apply",lease.current,75000)
                self.assertEqual(lease.phase,"pending_unknown")
                with self.assertRaises(ValueError):
                    lease.change("apply",lease.current,75000)
                self.assertEqual(write.call_count,1)


    def test_durable_pending_record_blocks_second_owner_and_replay(self):
        lease=self.lease()
        original=dict(lease.original)
        desired={"quota":75000,"periodUs":100000}
        token=lease.journal.mark(lease.group,lease.target,original,original,desired)
        recovered=QuotaJournal(lease.journal.directory)
        self.assertEqual(recovered.inspect(lease.group)["phase"],"pending_unknown")
        with self.assertRaises(ValueError):
            recovered.bind(lease.group,lease.target,original)
        with self.assertRaises(ValueError):
            recovered.mark(lease.group,lease.target,original,original,desired)
        with self.assertRaises(ValueError):
            recovered.finish(lease.group,"wrong-token",desired)
        with self.assertRaises(ValueError):
            recovered.finish(lease.group,token,original)
        recovered.close(lease.group)
        self.assertEqual(recovered.inspect(lease.group)["phase"],"pending_unknown")

    def test_mark_failure_prevents_kernel_write(self):
        lease=self.lease()
        with mock.patch.object(lease,"snapshot",return_value=lease.current), \
             mock.patch.object(lease.journal,"mark",side_effect=OSError("disk unavailable")), \
             mock.patch.object(q,"write_cpu_max") as write:
            with self.assertRaises(OSError):
                lease.change("apply",lease.current,75000)
            write.assert_not_called()
            self.assertEqual(lease.phase,"pending_unknown")

    def test_post_mark_drift_prevents_kernel_write(self):
        lease=self.lease()
        with mock.patch.object(lease,"snapshot",side_effect=[lease.current,ValueError("member joined")]), \
             mock.patch.object(q,"write_cpu_max") as write:
            with self.assertRaises(ValueError):
                lease.change("apply",lease.current,75000)
            write.assert_not_called()
        self.assertEqual(lease.journal.inspect(lease.group)["phase"],"pending_unknown")

    def test_completion_failure_keeps_durable_attempt(self):
        lease=self.lease()
        desired={"quota":75000,"periodUs":100000}
        with mock.patch.object(lease,"snapshot",side_effect=[lease.current,lease.current,desired]), \
             mock.patch.object(lease.journal,"finish",side_effect=OSError("disk unavailable")), \
             mock.patch.object(q,"write_cpu_max") as write:
            with self.assertRaises(OSError):
                lease.change("apply",lease.current,75000)
            self.assertEqual(write.call_count,1)
        self.assertEqual(lease.journal.inspect(lease.group)["phase"],"pending_unknown")


def write_setup(fd,name,value):
    # Test harness setup only, restricted to its own fresh delegated unit.
    handle=os.open(name,os.O_WRONLY|os.O_NOFOLLOW,dir_fd=fd)
    try:
        data=str(value).encode("ascii")
        if os.write(handle,data)!=len(data):
            raise RuntimeError("short setup write")
    finally:
        os.close(handle)


def existing_group_witness(parent,device):
    """A preexisting test leaf, separately created by the fixture, with two children."""
    import existing_group_control as existing
    name="witness-existing-group"
    os.mkdir(name,dir_fd=parent)
    fd=os.open(name,os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW,dir_fd=parent)
    children=[]
    try:
        targets=[]
        for _ in range(2):
            child=subprocess.Popen([sys.executable,"-u","-c",
                "import time; print('ready'); time.sleep(30)"],stdout=subprocess.PIPE,text=True)
            children.append(child)
            if child.stdout.readline().strip()!="ready":
                raise RuntimeError("disposable child failed")
            write_setup(fd,"cgroup.procs",child.pid)
            state,ident=birth_identity(child.pid)
            if state!="observed":
                raise RuntimeError("disposable identity missing")
            comm,birth=ident
            targets.append(dict(pid=child.pid,startTicks=birth,comm=comm))
        serial=0
        def invoke(target,operation,**extra):
            nonlocal serial
            serial+=1
            req=dict(target,serial=serial,resource="groupLimit",operation=operation,**extra)
            cp=subprocess.run([sys.executable,"-B",str(Path(existing.__file__)),
                "--request",json.dumps(req)],capture_output=True,text=True,timeout=5,check=True)
            result=json.loads(cp.stdout)
            if cp.stderr or any(result.get(k)!=req[k] for k in ("serial","pid","startTicks","comm","operation")):
                raise RuntimeError("group transport correlation failed")
            if result["state"] in ("unknown","refused"):
                raise RuntimeError("group transport refused: "+str(result.get("error")))
            return result
        for kind,amount,direction,dev in (("cpu",75000,None,None),("swap",128,None,None),
                ("tasks",16,None,None),("io",32,"read",device)):
            key=existing.normalize_control(kind,dev)
            original=existing.read_value(fd,key)
            plan=invoke(targets[0],"review",kind=kind,change="apply",amount=amount,
                direction=direction,device=dev)["plan"]
            if plan["scope"]["members"]!=sorted(targets,key=lambda t:t["pid"]) or existing.read_value(fd,key)!=original:
                raise RuntimeError("exact group review omitted a member or changed the controller")
            result=invoke(targets[0],"confirm",plan=plan)
            if result["state"]!="applied" or existing.read_value(fd,key)!=plan["requested"]:
                raise RuntimeError("existing group apply mismatch")
            # A separate process and different selected member recover the same original.
            restore=invoke(targets[1],"review",kind=kind,change="restore",amount=None,
                direction=None,device=dev)["plan"]
            if restore["original"]!=plan["original"] or existing.read_value(fd,key)!=plan["requested"]:
                raise RuntimeError("existing group original lost or review changed controller")
            result=invoke(targets[1],"confirm",plan=restore)
            if result["state"]!="restored" or existing.read_value(fd,key)!=original:
                raise RuntimeError("existing group restore mismatch")
        if any(child.poll() is not None for child in children):
            raise RuntimeError("disposable group member lost")
        print("KILL_EXISTING_GROUP_REAL_ROUNDTRIP",flush=True)
    finally:
        for child in children:
            if child.poll() is None:
                child.terminate()
            try:
                child.wait(timeout=5)
            except subprocess.TimeoutExpired:
                child.kill()
                child.wait(timeout=5)
            child.stdout.close()
        os.close(fd)
        os.rmdir(name,dir_fd=parent)


def real_witness():
    if os.geteuid()==0 or os.getuid()!=os.geteuid():
        raise RuntimeError("unprivileged witness required")
    # The workflow explicitly starts this process inside a fresh transient
    # systemd service with a delegated CPU subtree. Never use an arbitrary
    # existing session or caller-supplied target.
    path=unified_membership(Path("/proc/self/cgroup").read_text())
    unit=os.environ.get("POST_APOLLO_QUOTA_TEST_UNIT","")
    if not unit.startswith("post-apollo-group-ci-") or not unit.endswith(".service") or path.rsplit("/",1)[-1]!=unit:
        raise RuntimeError("disposable unit identity required")
    mid=group_mount(Path("/proc/self/mountinfo").read_text())
    parent=open_group(path,mid)
    supervisor=None
    leaf=None
    child=None
    try:
        if group_members(group_fd_read(parent,"cgroup.procs"))!=[os.getpid()]:
            raise RuntimeError("test unit not exclusively occupied")
        # Move only this test harness to a new supervisor leaf, not an
        # existing desktop process. CPU subtree needs an empty parent.
        os.mkdir("witness-supervisor",dir_fd=parent)
        supervisor=os.open("witness-supervisor",os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW,dir_fd=parent)
        write_setup(supervisor,"cgroup.procs",os.getpid())
        if group_members(group_fd_read(parent,"cgroup.procs")):
            raise RuntimeError("parent not empty")
        controllers={"cpu","memory","pids","io"}
        if not controllers.issubset(group_fd_read(parent,"cgroup.controllers").split()):
            raise RuntimeError("required test controllers unavailable")
        write_setup(parent,"cgroup.subtree_control","+cpu +memory +pids +io")
        leaf=q.OwnedCpuQuotaLeaf(parent)
        child=subprocess.Popen([sys.executable,"-u","-c",
            "import time; print('ready'); time.sleep(30)"],stdout=subprocess.PIPE,text=True)
        if child.stdout.readline().strip()!="ready":
            raise RuntimeError("child failed to start")
        state,ident=birth_identity(child.pid)
        if state!="observed":
            raise RuntimeError("child identity unavailable")
        comm,birth=ident
        # Only the child just created and kept in this harness's custody.
        write_setup(leaf.fd,"cgroup.procs",child.pid)
        original=leaf.bind(child.pid,birth,comm)
        desired=75000 if original["periodUs"]==100000 else original["periodUs"]
        if original["quota"]==desired:
            desired=original["periodUs"]*2
        observed=leaf.change("apply",original,desired)
        if observed!=cpu_max_value(group_fd_read(leaf.fd,"cpu.max")) or observed["quota"]!=desired:
            raise RuntimeError("quota readback mismatch")
        recovered=QuotaJournal(leaf.journal.directory).inspect(leaf.group)
        if recovered["phase"]!="managed" or recovered["original"]!=original or recovered["current"]!=observed:
            raise RuntimeError("persistent quota evidence missing")
        restored=leaf.change("restore",observed)
        if restored!=original or cpu_max_value(group_fd_read(leaf.fd,"cpu.max"))!=original:
            raise RuntimeError("original quota not restored")
        if child.poll() is not None:
            raise RuntimeError("disposable child lost")
        if QuotaJournal(leaf.journal.directory).inspect(leaf.group)["phase"]!="observed":
            raise RuntimeError("restored custody missing")
        print("KILL_CPU_QUOTA_REAL_ROUNDTRIP",flush=True)
        # The same owned leaf and target, not a second group or service.
        for kind,amount in (("swap",128),("tasks",16)):
            captured=leaf.limits.capture(kind)
            if captured["current"]["value"]!="max":
                raise RuntimeError("fresh disposable controller baseline not max")
            applied=leaf.limits.change(kind,"apply",captured["current"],amount)
            key=limits_backend.control_key(kind)
            expected=amount*limits_backend.MIB if kind=="swap" else amount
            if applied["current"]["value"]!=expected or limits_backend.observe(leaf.fd,key)!=applied["current"]:
                raise RuntimeError(kind+" readback mismatch")
            persisted=limits_backend.GroupLimitJournal(leaf.journal.directory).inspect(leaf.group,key)
            if persisted!=applied:
                raise RuntimeError(kind+" custody mismatch")
            restored=leaf.limits.change(kind,"restore",applied["current"])
            if restored["current"]!=captured["current"] or limits_backend.observe(leaf.fd,key)!=captured["current"]:
                raise RuntimeError(kind+" restore mismatch")
            print("KILL_GROUP_"+kind.upper()+"_REAL_ROUNDTRIP",flush=True)
        # Select an actual whole block device with stable disk sequence;
        # only this disposable cgroup's controller is written, not the device.
        device=None
        for candidate in sorted(Path("/sys/dev/block").iterdir()):
            try:
                witness=limits_backend.device_witness(candidate.name)
                if "/virtual/" not in witness["path"]:
                    device=candidate.name
                    break
            except (OSError,ValueError):
                continue
        if device is None:
            raise RuntimeError("no supported physical block device for real io.max witness")
        captured=leaf.limits.capture("io",device)
        read=leaf.limits.change("io","apply",captured["current"],32,"read",device)
        both=leaf.limits.change("io","apply",read["current"],64,"write",device)
        key=limits_backend.control_key("io",device)
        expected=dict(captured["current"]["value"],rbps=32*limits_backend.MIB,wbps=64*limits_backend.MIB)
        if both["current"]["value"]!=expected or limits_backend.observe(leaf.fd,key)!=both["current"]:
            raise RuntimeError("bandwidth controller readback mismatch")
        if limits_backend.GroupLimitJournal(leaf.journal.directory).inspect(leaf.group,key)!=both:
            raise RuntimeError("bandwidth custody mismatch")
        restored=leaf.limits.change("io","restore",both["current"],device=device)
        if restored["current"]!=captured["current"] or limits_backend.observe(leaf.fd,key)!=captured["current"]:
            raise RuntimeError("bandwidth original not restored")
        if child.poll() is not None or leaf.snapshot(leaf.target)!=original:
            raise RuntimeError("independent CPU quota or target changed")
        print("KILL_GROUP_IO_REAL_ROUNDTRIP",flush=True)
        existing_group_witness(parent,device)
    finally:
        if child is not None:
            if child.poll() is None:
                child.terminate()
            try:
                child.wait(timeout=5)
            except subprocess.TimeoutExpired:
                child.kill()
                child.wait(timeout=5)
            child.stdout.close()
        if leaf is not None:
            leaf.close_empty()
        if supervisor is not None:
            os.close(supervisor)
        os.close(parent)


if __name__=="__main__":
    if sys.argv[1:]==["--disposable-unit"]:
        with tempfile.TemporaryDirectory(prefix="kill-quota-journal-") as state_dir:
            with mock.patch.dict(os.environ,{"XDG_STATE_HOME":state_dir}):
                real_witness()
    else:
        unittest.main()
