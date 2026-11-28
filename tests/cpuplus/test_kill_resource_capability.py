#!/usr/bin/env python3
"""Hosted disposable-process-only K8c contracts, no host modification."""
import importlib.util
import json
import os
import resource
import pathlib
import subprocess
import sys
import unittest
from unittest import mock

HERE=pathlib.Path(__file__).resolve()
SOURCE=HERE.parents[2]/"services"/"kill"/"resource_capability_probe.py"
sys.path.insert(0,str(SOURCE.parent))
spec=importlib.util.spec_from_file_location("resource_capability_probe",SOURCE)
cap=importlib.util.module_from_spec(spec)
spec.loader.exec_module(cap)

class ProbeTest(unittest.TestCase):
    def test_invalid_and_stale_never_probe_resources(self):
        self.assertEqual(cap.observe(0,1,"x")["state"],"invalid_target")
        self.assertEqual(cap.observe(10,0,"x")["state"],"invalid_target")
        with mock.patch.object(cap,"birth_identity",return_value=("observed",("other",7))):
            self.assertEqual(cap.observe(10,7,"target")["state"],"stale_or_unobservable")

    def test_cgroup_escape_and_v1_are_not_supported(self):
        with mock.patch.object(cap,"bounded_read",return_value=("observed","0::/../../tmp\n")):
            with mock.patch.object(cap,"source_observation",return_value="observed"):
                self.assertEqual(cap.cgroup_directory(123)[0],"invalid")
        with mock.patch.object(cap,"bounded_read",return_value=("observed","2:cpu:/a\n")):
            self.assertEqual(cap.cgroup_directory(123)[0],"not_cgroup_v2")

    def test_disposable_child_does_not_attempt_mutation(self):
        child=subprocess.Popen([sys.executable,"-c","import time; time.sleep(30)"])
        try:
            state,identity=cap.birth_identity(child.pid)
            self.assertEqual(state,"observed")
            name,birth=identity
            result=cap.observe(child.pid,birth,name)
            self.assertEqual(result["state"],"observed")
            self.assertEqual(result["target"],{"pid":child.pid,"startTicks":birth,"comm":name})
            evidence=result["resources"]["cpu"]["priority_evidence"]
            self.assertEqual(evidence["scope"],"leader_thread")
            self.assertEqual(evidence["nice"],os.getpriority(os.PRIO_PROCESS,child.pid))
            self.assertEqual(evidence["scheduler"],os.sched_getscheduler(child.pid))
            self.assertEqual(evidence["mutation_permission"],"not_verified")
            self.assertEqual(evidence["restoration_permission"],"not_verified")
            self.assertEqual(evidence["rlimit_nice_soft"],resource.prlimit(child.pid,resource.RLIMIT_NICE)[0])
            group=result["resources"]["cpu"]["group_scope"]
            self.assertEqual(group["scope"],"cgroup")
            self.assertEqual(group["ownership"],"not_established")
            self.assertFalse(group["mutationAdmitted"])
            self.assertEqual(group["writePermission"],"not_verified")
            if group["state"]=="observed":
                self.assertGreaterEqual(group["memberCount"],1)
                self.assertIn("localCpuMax",group)
            self.assertEqual(set(result["resources"]),set(cap.CATEGORIES))
            for value in result["resources"].values():
                self.assertEqual(value["actuation"],"not_verified")
                self.assertEqual(value["permission_to_change"],"not_verified")
            self.assertEqual(result["resources"]["network"]["observation"]["per_process_attribution"],"not_verified")
            self.assertEqual(cap.observe(child.pid,birth+1,name)["state"],"stale_or_unobservable")
            p=subprocess.run([sys.executable,str(SOURCE),"--pid",str(child.pid),
                "--start-ticks",str(birth),"--comm",name],capture_output=True,text=True,timeout=5)
            self.assertEqual(p.returncode,0,p.stderr)
            self.assertEqual(json.loads(p.stdout)["state"],"observed")
            self.assertIsNone(child.poll())
        finally:
            child.terminate()
            child.wait(timeout=5)

    def test_exact_cpu_max_values(self):
        self.assertEqual(cap.cpu_max_value("max 100000\n"),{"quota":"max","periodUs":100000})
        self.assertEqual(cap.cpu_max_value("75000 100000"),{"quota":75000,"periodUs":100000})
        for raw in ("","0 100000","999 100000","max 0","max 1000001",
                    "max 100000 extra","-1 100000","MAX 100000","1.5 100000"):
            with self.subTest(raw=raw), self.assertRaises(ValueError):
                cap.cpu_max_value(raw)

    def test_group_path_and_mount_resolution_fail_closed(self):
        self.assertEqual(cap.unified_membership("0::/user.slice/test.scope\n"),"/user.slice/test.scope")
        self.assertEqual(cap.unified_membership("0::/\n"),"/")
        for raw in ("2:cpu:/a","0::/../../tmp","0::/a//b","0::/a/.",
                    "0::/a\n0::/b","0::relative","0::/a\\040b"):
            with self.subTest(raw=raw), self.assertRaises(ValueError):
                cap.unified_membership(raw)
        good="30 22 0:27 / /sys/fs/cgroup rw - cgroup2 cgroup rw"
        self.assertEqual(cap.group_mount(good),30)
        for raw in ("",good+"\n"+good,good.replace(" / /sys"," /subtree /sys"),
                    good.replace("cgroup2","tmpfs")):
            with self.subTest(raw=raw), self.assertRaises(ValueError):
                cap.group_mount(raw)

    def test_group_membership_is_bounded_and_not_authority(self):
        self.assertEqual(cap.group_members("20\n10\n"),[10,20])
        self.assertEqual(cap.group_descendants("nr_descendants 2\nnr_dying_descendants 0\n"),2)
        for raw in ("10 10","0","-1","2147483648","a"," ".join(str(n) for n in range(1,1026))):
            with self.subTest(raw=raw), self.assertRaises(ValueError):
                cap.group_members(raw)
        for raw in ("","nr_descendants -1","nr_descendants 0\nnr_descendants 1"):
            with self.subTest(raw=raw), self.assertRaises(ValueError):
                cap.group_descendants(raw)

    def test_group_scope_refuses_namespace_mismatch_before_open(self):
        with mock.patch.object(cap.os,"readlink",side_effect=["cgroup:[1]","cgroup:[2]"]), \
             mock.patch.object(cap.os,"open") as opened:
            result=cap.observe_cpu_group(123)
        opened.assert_not_called()
        self.assertEqual(result["state"],"unavailable")
        self.assertFalse(result["mutationAdmitted"])

    def test_group_scope_single_member_and_shared_are_both_unowned(self):
        import io
        from types import SimpleNamespace
        mount=b"30 22 0:27 / /sys/fs/cgroup rw - cgroup2 cgroup rw\n"
        for members,desc,classification in (("123\n",0,"single_member_snapshot"),
                                               ("123\n124\n",0,"shared_or_nested"),
                                               ("123\n",2,"shared_or_nested")):
            rows={"cgroup.type":"domain","cgroup.procs":members,
                  "cgroup.stat":f"nr_descendants {desc}\n","cpu.max":"75000 100000"}
            with mock.patch.object(cap.os,"readlink",return_value="same"), \
                 mock.patch.object(cap,"bounded_read",return_value=("observed","0::/test.scope")), \
                 mock.patch("builtins.open",side_effect=lambda *a,**k:io.BytesIO(mount)), \
                 mock.patch.object(cap,"open_group",side_effect=[31,32]), \
                 mock.patch.object(cap.os,"fstat",return_value=SimpleNamespace(st_dev=1,st_ino=2)), \
                 mock.patch.object(cap.os,"close"), \
                 mock.patch.object(cap,"group_fd_read",side_effect=lambda fd,name:rows[name]):
                result=cap.observe_cpu_group(123)
            self.assertEqual(result["state"],"observed",result)
            self.assertEqual(result["classification"],classification)
            self.assertEqual(result["ownership"],"not_established")
            self.assertFalse(result["mutationAdmitted"])
            self.assertEqual(result["localCpuMax"],{"quota":75000,"periodUs":100000})

    def test_group_drift_discards_partial_evidence(self):
        import io
        from types import SimpleNamespace
        mount=b"30 22 0:27 / /sys/fs/cgroup rw - cgroup2 cgroup rw\n"
        rows=["domain","123\n","nr_descendants 0","max 100000",
              "domain","123\n124\n","nr_descendants 0","max 100000"]
        with mock.patch.object(cap.os,"readlink",return_value="same"), \
             mock.patch.object(cap,"bounded_read",return_value=("observed","0::/test.scope")), \
             mock.patch("builtins.open",return_value=io.BytesIO(mount)), \
             mock.patch.object(cap,"open_group",return_value=31), \
             mock.patch.object(cap.os,"fstat",return_value=SimpleNamespace(st_dev=1,st_ino=2)), \
             mock.patch.object(cap.os,"close"), \
             mock.patch.object(cap,"group_fd_read",side_effect=rows):
            result=cap.observe_cpu_group(123)
        self.assertEqual(result["state"],"unavailable")
        self.assertNotIn("localCpuMax",result)
        self.assertFalse(result["mutationAdmitted"])

    def test_priority_permission_failure_is_not_a_zero_nice(self):
        with mock.patch.object(cap.os,"getpriority",side_effect=PermissionError()):
            evidence=cap.priority_evidence(123)
        self.assertIsNone(evidence["nice"])
        self.assertEqual(evidence["read_state"],"permission_denied")
        self.assertEqual(evidence["restoration_permission"],"not_verified")

    def test_stale_during_observation_discards_evidence(self):
        with mock.patch.object(cap,"birth_identity",side_effect=[
                ("observed",("x",1)),("observed",("x",2))]):
            with mock.patch.object(cap,"source_observation",return_value="missing"):
                with mock.patch.object(cap,"cgroup_directory",return_value=("missing",None)):
                    with mock.patch.object(cap,"drm_fdinfo",return_value="not_observed"):
                        self.assertEqual(cap.observe(99,1,"x")["state"],"stale_during_observation")

    def test_group_limit_exact_values_and_independent_missing_controller(self):
        values={"memory.swap.max":"0\n","pids.max":"max\n","pids.current":"7\n",
                "io.max":"8:0 rbps=33554432 wbps=max riops=15 wiops=max\n"}
        with mock.patch.object(cap,"group_fd_read",side_effect=lambda fd,name:values[name]):
            result=cap.sample_group_limits(123)
        self.assertEqual(result["swap"],{"state":"observed","max":"0"})
        self.assertEqual(result["tasks"],{"state":"observed","max":"max","current":"7"})
        self.assertEqual(result["io"]["rows"],[{"device":"8:0","rbps":"33554432","wbps":"max","riops":"15","wiops":"max"}])
        def missing(fd,name):
            if name=="memory.swap.max":
                raise FileNotFoundError(name)
            return values[name]
        with mock.patch.object(cap,"group_fd_read",side_effect=missing):
            result=cap.sample_group_limits(123)
        self.assertEqual(result["swap"],{"state":"unavailable"})
        self.assertEqual(result["tasks"]["state"],"observed")

    def test_group_limit_drift_is_independently_unavailable(self):
        before={"swap":{"state":"observed","max":"0"},"tasks":{"state":"observed","max":"16","current":"2"},
                "io":{"state":"observed","rows":[]}}
        after=dict(before,tasks={"state":"observed","max":"16","current":"3"})
        result=cap.stable_group_limits(before,after)
        self.assertEqual(result["tasks"],{"state":"unavailable"})
        self.assertEqual(result["swap"],before["swap"])
        self.assertEqual(result["io"],before["io"])

    def test_group_io_evidence_bound_and_exact_decimal(self):
        values={"memory.swap.max":"9223372036854775807","pids.max":"0","pids.current":"1",
                "io.max":"\n".join(f"8:{i} rbps=1" for i in range(33))}
        with mock.patch.object(cap,"group_fd_read",side_effect=lambda fd,name:values[name]):
            result=cap.sample_group_limits(123)
        self.assertEqual(result["swap"]["max"],"9223372036854775807")
        self.assertEqual(result["io"],{"state":"unavailable"})

    def test_discovery_uses_group_activity_even_without_configured_rows(self):
        import cgroup_limit_values as values
        sample={"memory.swap.max":"max","pids.max":"max","pids.current":"1",
                "io.max":"","io.stat":"8:0 rbytes=4096 wbytes=0\n8:1 rbytes=0 wbytes=0\n"}
        def witness(dev):
            if dev=="8:1":
                raise ValueError("partition")
            return {"path":"/sys/devices/test/block/sda","diskseq":"7"}
        with mock.patch.object(cap,"group_fd_read",side_effect=lambda fd,name:sample[name]), \
             mock.patch.object(values,"device_witness",side_effect=witness):
            result=cap.sample_group_limits(123,include_devices=True)
        self.assertEqual(result["io"]["rows"],[])
        self.assertEqual(result["io"]["devices"],[{"device":"8:0","name":"sda","diskseq":"7"}])

    def test_discovery_refuses_device_reuse_and_overflow(self):
        import cgroup_limit_values as values
        one={"path":"/sys/devices/test/block/sda","diskseq":"7"}
        two=dict(one,diskseq="8")
        with mock.patch.object(values,"device_witness",side_effect=[one,two]):
            self.assertEqual(values.discover_devices("8:0 rbytes=1",{}),[])
        with self.assertRaises(ValueError):
            values.discover_devices("\n".join(f"8:{i} rbytes=1" for i in range(33)),{})

if __name__=="__main__":
    unittest.main()
