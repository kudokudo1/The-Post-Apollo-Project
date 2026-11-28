"""Test only: exercise freshly created cgroup leaf, not existing applications."""
import os
from pathlib import Path
import subprocess
import sys
import unittest
from unittest import mock

sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"services/kill"))
import owned_cpu_quota as q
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
        with mock.patch.object(lease,"snapshot",side_effect=[original,desired,desired,original]), \
             mock.patch.object(q,"write_cpu_max") as write:
            self.assertEqual(lease.change("apply",original,75000),desired)
            self.assertEqual(lease.phase,"managed")
            self.assertEqual(lease.change("restore",desired),original)
            self.assertEqual(lease.phase,"observed")
        self.assertEqual(write.call_args_list,[mock.call(123,desired),mock.call(123,original)])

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
            with mock.patch.object(lease,"snapshot",side_effect=[lease.current,lease.current]), \
                 mock.patch.object(q,"write_cpu_max",side_effect=error) as write:
                with self.assertRaises((OSError,ValueError)):
                    lease.change("apply",lease.current,75000)
                self.assertEqual(lease.phase,"pending_unknown")
                with self.assertRaises(ValueError):
                    lease.change("apply",lease.current,75000)
                self.assertEqual(write.call_count,1)


def write_setup(fd,name,value):
    # Test harness setup only, restricted to its own fresh delegated unit.
    handle=os.open(name,os.O_WRONLY|os.O_NOFOLLOW,dir_fd=fd)
    try:
        data=str(value).encode("ascii")
        if os.write(handle,data)!=len(data):
            raise RuntimeError("short setup write")
    finally:
        os.close(handle)


def real_witness():
    if os.geteuid()==0 or os.getuid()!=os.geteuid():
        raise RuntimeError("unprivileged witness required")
    # The workflow explicitly starts this process inside a fresh transient
    # systemd service with a delegated CPU subtree. Never use an arbitrary
    # existing session or caller-supplied target.
    path=unified_membership(Path("/proc/self/cgroup").read_text())
    unit=os.environ.get("POST_APOLLO_QUOTA_TEST_UNIT","")
    if not unit.startswith("post-apollo-quota-ci-") or not unit.endswith(".service") or path.rsplit("/",1)[-1]!=unit:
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
        if "cpu" not in group_fd_read(parent,"cgroup.controllers").split():
            raise RuntimeError("CPU delegation unavailable")
        write_setup(parent,"cgroup.subtree_control","+cpu")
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
        restored=leaf.change("restore",observed)
        if restored!=original or cpu_max_value(group_fd_read(leaf.fd,"cpu.max"))!=original:
            raise RuntimeError("original quota not restored")
        if child.poll() is not None:
            raise RuntimeError("disposable child lost")
        print("KILL_CPU_QUOTA_REAL_ROUNDTRIP",flush=True)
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
        real_witness()
    else:
        unittest.main()
