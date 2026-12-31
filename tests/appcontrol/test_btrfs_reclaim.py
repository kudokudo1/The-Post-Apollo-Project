#!/usr/bin/env python3
import errno
import importlib.machinery
import importlib.util
import io
import pathlib
import struct
import types
import unittest
from unittest.mock import patch

ROOT=pathlib.Path(__file__).resolve().parents[2]
loader=importlib.machinery.SourceFileLoader("reclaim",str(ROOT/"scripts/post-apollo-btrfs-reclaim"))
spec=importlib.util.spec_from_loader(loader.name,loader)
m=importlib.util.module_from_spec(spec)
loader.exec_module(m)
FSID="aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee"
MID=71

class Reclaim(unittest.TestCase):
    def scenario(self, *, mount_current=True, fsid=FSID, opened_mount=MID,
                 existing=False, status_error=None, exclusive="none", action_error=None,
                 current_after=True, flags=4, before=1<<20, after=1<<30, data_used=32768):
        calls=[]
        identity=(fsid,1,1)
        def ioctl(fd,request,args,mutate):
            self.assertEqual(fd,42)
            calls.append(request)
            if request==m.BALANCE_STATUS:
                if status_error: raise OSError(status_error,"fixture")
                if existing: return 0
                raise OSError(errno.ENOTCONN,"idle")
            self.assertEqual(request,m.BALANCE_START)
            self.assertEqual(len(args),1024)
            exact=bytearray(1024)
            struct.pack_into("=Q",exact,0,1)
            struct.pack_into("=Q",exact,80,2)
            self.assertEqual(args,exact) # no metadata/system or arbitrary flags
            if action_error: raise OSError(action_error,"fixture")
            struct.pack_into("=QQQ",args,424,9,12,3)
        def integer(path):
            if path.endswith("/metadata/flags"): return flags
            if path.endswith("/data/bytes_used"):
                if data_used is None: raise ValueError("missing data counter")
                return data_used
            return 1
        with patch.object(m,"mounted",side_effect=[mount_current,mount_current,current_after]) as mounted, \
             patch.object(m,"mount_id",return_value=opened_mount), \
             patch.object(m,"fs_identity",return_value=identity), \
             patch.object(m.os,"open",return_value=42),patch.object(m.os,"close") as close, \
             patch.object(m.os,"fstatvfs",return_value=types.SimpleNamespace(f_flag=0)), \
             patch.object(m,"integer",side_effect=integer), \
             patch.object(m,"unallocated",side_effect=[before,after]), \
             patch.object(m.fcntl,"ioctl",side_effect=ioctl), \
             patch("builtins.open",return_value=io.StringIO(exclusive)):
            receipt=m.authorized_reclaim("/var",FSID,MID)
            if mount_current: close.assert_called_once_with(42)
        return receipt,calls
    def test_exact_reclaim_and_measured_receipt(self):
        result,calls=self.scenario()
        self.assertEqual(calls,[m.BALANCE_STATUS,m.BALANCE_START])
        self.assertEqual(result,{"version":2,"state":"completed","fsid":FSID,"mountId":MID,
                                "beforeBytes":1<<20,"afterBytes":1<<30,"deltaBytes":(1<<30)-(1<<20),
                                "capacityOutcome":"gained","dataUsedBytes":32768,"expectedGroups":9,
                                "consideredGroups":12,"completedGroups":3})
    def test_stale_identity_and_remount_refuse(self):
        for kwargs in ({"mount_current":False},{"fsid":"00000000-0000-0000-0000-000000000000"},{"opened_mount":72}):
            result,calls=self.scenario(**kwargs)
            self.assertEqual(result["state"],"stale-target")
            self.assertEqual(calls,[])
    def test_busy_paused_failure_and_mixed_refuse(self):
        for kwargs,state in (({"existing":True},"balance-already-exists"),
                             ({"status_error":errno.EPERM},"status-unavailable"),
                             ({"exclusive":"balance"},"exclusive-operation-active"),
                             ({"flags":5},"unsupported-allocation")):
            receipt,calls=self.scenario(**kwargs)
            self.assertEqual(receipt["state"],state)
            self.assertNotIn(m.BALANCE_START,calls)
    def test_race_and_failed_readback_not_success_or_retry(self):
        receipt,calls=self.scenario(action_error=errno.EINPROGRESS)
        self.assertEqual(receipt["state"],"not-verified")
        self.assertEqual(calls.count(m.BALANCE_START),1)
        receipt,calls=self.scenario(current_after=False)
        self.assertEqual(receipt["state"],"readback-unavailable")
        self.assertEqual(calls.count(m.BALANCE_START),1)
    def test_no_reclaimed_bytes_can_be_honest_success(self):
        receipt,_=self.scenario(before=0,after=0)
        self.assertEqual(receipt["state"],"completed")
        self.assertEqual(receipt["beforeBytes"],receipt["afterBytes"])
        self.assertEqual(receipt["capacityOutcome"],"no-change")
        self.assertEqual(receipt["deltaBytes"],0)
    def test_decreased_physical_unallocated_is_not_gain(self):
        receipt,calls=self.scenario(before=8027897856,after=7163871232)
        self.assertEqual(receipt["state"],"completed")
        self.assertEqual(receipt["completedGroups"],3)
        self.assertEqual(receipt["capacityOutcome"],"decreased")
        self.assertEqual(receipt["deltaBytes"],-864026624)
        self.assertEqual(calls.count(m.BALANCE_START),1)
    def test_empty_pool_may_allocate_so_refuse_before_balance(self):
        receipt,calls=self.scenario(data_used=0,before=8027897856)
        self.assertEqual(receipt,{"version":2,"state":"empty-data-pool","dataUsedBytes":0,"unallocatedBytes":8027897856})
        self.assertEqual(calls,[m.BALANCE_STATUS])
        receipt,calls=self.scenario(data_used=None)
        self.assertEqual(receipt["state"],"preflight-unavailable")
        self.assertNotIn(m.BALANCE_START,calls)
    def test_no_arbitrary_filters_or_uninstalled_execution(self):
        with patch.object(m,"installed",return_value=False),patch.object(m,"authorized_reclaim") as run:
            self.assertEqual(m.main(["probe"])["state"],"helper-not-installed")
            self.assertEqual(m.main(["reclaim-empty-data","/var",FSID,str(MID)])["state"],"authorization-required")
            self.assertEqual(m.main(["reclaim-empty-data","/var",FSID,str(MID),"--force"])["state"],"invalid-request")
            run.assert_not_called()

if __name__=="__main__":
    unittest.main()
