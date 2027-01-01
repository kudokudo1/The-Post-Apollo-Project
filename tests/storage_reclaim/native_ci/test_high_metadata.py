#!/usr/bin/python3
"""Pure strict counters and actual temporary xattr fixture, no Btrfs/device IO."""
import errno
import contextlib
import io
import json
import re
import sys
import hashlib
import os
import pathlib
import runpy
import tempfile
import unittest
from unittest.mock import patch

ROOT=pathlib.Path(__file__).resolve().parents[3]
HERE=pathlib.Path(__file__).resolve().parent
P=runpy.run_path(str(HERE/"metadata-pressure.py"),run_name="metadata_fixture")
MIB=1048576


class HighMetadata(unittest.TestCase):
    def test_independent_accurate_bytes_not_percent(self):
        sample="""Overall:
    Device size: 8589934592
    Device unallocated: 1048576
Metadata,DUP: Size:268435456, Used:241591911 (90.00%)
"""
        expected=dict(deviceSize=8589934592,physicalUnallocated=MIB,
                      metadataTotal=268435456,metadataUsed=241591911)
        self.assertEqual(P["parse_usage"](sample),expected)
        for broken in (sample.replace("268435456","256MiB"),sample.replace("Metadata,DUP","Metadata,single"),
                       sample+"Metadata,DUP: Size:268435456, Used:241591911 (90.00%)\n"):
            with self.assertRaises(ValueError):P["parse_usage"](broken)
        c={**expected,"dataUsed":1,"dataTotal":1024*MIB+1}
        self.assertTrue(P["strict_witness"](c))
        self.assertFalse(P["strict_witness"]({**c,"metadataUsed":241591910}))
        self.assertFalse(P["strict_witness"]({**c,"physicalUnallocated":MIB+1}))
        self.assertFalse(P["strict_witness"]({**c,"dataUsed":0}))
        self.assertFalse(P["strict_witness"]({**c,"dataTotal":1024*MIB}))
        self.assertTrue(P["percent_at_least"](90,100,90))
        self.assertFalse(P["percent_at_least"](8999,10000,90))
        self.assertFalse(P["percent_at_least"](0,0,90))

    def actual_fixture(self):
        tmp=tempfile.TemporaryDirectory(prefix="pa-metadata-unit-")
        self.addCleanup(tmp.cleanup)
        fd=os.open(tmp.name,os.O_RDONLY|os.O_DIRECTORY)
        self.addCleanup(os.close,fd)
        # Verify the disposable test filesystem supports ordinary user xattr.
        probe=os.open("probe",os.O_WRONLY|os.O_CREAT|os.O_EXCL,0o600,dir_fd=fd)
        try:
            try:os.setxattr(probe,"user.fixture",b"x",os.XATTR_CREATE)
            except OSError as e:
                if e.errno in (errno.ENOTSUP,errno.EOPNOTSUPP,errno.EPERM):
                    self.skipTest("test filesystem has no user xattrs")
                raise
        finally:os.close(probe)
        return tmp.name,fd

    @staticmethod
    def observed(percent,physical=MIB):
        return dict(physicalUnallocated=physical,dataUsed=1,dataTotal=1024*MIB+1,
                    metadataUsed=percent,metadataTotal=100)

    def test_bounded_real_xattr_corpus_and_detect_changed(self):
        mount,fd=self.actual_fixture()
        rows=iter([self.observed(85),self.observed(91),self.observed(93)])
        commits=[]
        with patch.dict(P["prepare"].__globals__,{"XATTR_SIZE":128,"MAX_ATTRIBUTES":32}):
            manifest=P["prepare"](mount,fd,lambda:next(rows),lambda:commits.append(1))
            self.assertEqual(manifest["counts"],[16,4])
            self.assertEqual(manifest["attributes"],20)
            self.assertEqual(len(commits),2)
            directory=os.open(P["CORPUS"],os.O_RDONLY|os.O_DIRECTORY,dir_fd=fd)
            try:
                self.assertEqual(P["verify_corpus"](directory,manifest["counts"]),manifest["sha256"])
                file=os.open("batch-00000",os.O_RDWR,dir_fd=directory)
                try:os.setxattr(file,P["attr_name"](0),b"altered",os.XATTR_REPLACE)
                finally:os.close(file)
                with self.assertRaises(ValueError):P["verify_corpus"](directory,manifest["counts"])
            finally:os.close(directory)

    def test_fresh_directory_description_and_exact_inventory_diagnostics(self):
        mount,fd=self.actual_fixture()
        rows=iter([self.observed(85),self.observed(91),self.observed(93)])
        real_listdir=os.listdir
        writer=[]
        real_open=os.open
        def pinned_open(name,*args,**kwargs):
            result=real_open(name,*args,**kwargs)
            if name==P["CORPUS"] and kwargs.get("dir_fd")==fd:
                writer.append(result)
            return result
        def stale_snapshot(directory):
            # Btrfs may snapshot the last index before ordinary writes. Model
            # that exact semantic on filesystems that enumerate new entries.
            if writer and directory==writer[0]:return []
            return real_listdir(directory)
        with patch.dict(P["prepare"].__globals__,{"XATTR_SIZE":128,"MAX_ATTRIBUTES":32}):
            with patch("os.open",side_effect=pinned_open),patch("os.listdir",side_effect=stale_snapshot):
                manifest=P["prepare"](mount,fd,lambda:next(rows),lambda:None)
            self.assertEqual(manifest["attributes"],20)
            directory=real_open(P["CORPUS"],os.O_RDONLY|os.O_DIRECTORY,dir_fd=fd)
            try:
                self.assertEqual(P["verify_corpus"](directory,manifest["counts"]),manifest["sha256"])
                os.rename("batch-00001","batch-99999",src_dir_fd=directory,dst_dir_fd=directory)
                with contextlib.redirect_stdout(io.StringIO()) as log:
                    with self.assertRaisesRegex(ValueError,"CORPUS_INVENTORY_CHANGED"):
                        P["verify_corpus"](directory,manifest["counts"])
                diagnostic=json.loads(log.getvalue().split(" // ",1)[1])
                self.assertEqual(diagnostic["missingGenerated"],["batch-00001"])
                self.assertEqual(diagnostic["extraGenerated"],["batch-99999"])
                self.assertEqual(diagnostic["missing"],1)
                self.assertEqual(diagnostic["extra"],1)
            finally:os.close(directory)

    def test_enospc_stops_first_batch_no_delete_or_retry(self):
        mount,fd=self.actual_fixture()
        calls=[];real=os.setxattr;commits=[]
        def write(file,name,value,flags):
            calls.append(name)
            if len(calls)==2:raise OSError(errno.ENOSPC,"fixture")
            real(file,name,value,flags)
        with patch.dict(P["prepare"].__globals__,{"XATTR_SIZE":128,"MAX_ATTRIBUTES":16}),patch("os.setxattr",side_effect=write):
            with self.assertRaises(OSError) as error:
                P["prepare"](mount,fd,lambda:self.observed(85),lambda:commits.append(1))
            self.assertEqual(error.exception.errno,errno.ENOSPC)
        self.assertEqual(len(calls),2);self.assertEqual(commits,[])
        self.assertTrue((pathlib.Path(mount)/P["CORPUS"]/"batch-00000").exists())

    def test_unallocated_change_blocks_without_second_batch(self):
        mount,fd=self.actual_fixture();commits=[]
        rows=iter([self.observed(85),self.observed(93,MIB+4096)])
        with patch.dict(P["prepare"].__globals__,{"XATTR_SIZE":128,"MAX_ATTRIBUTES":32}):
            with self.assertRaisesRegex(ValueError,"PRESSURE_CHANGED_UNALLOCATED"):
                P["prepare"](mount,fd,lambda:next(rows),lambda:commits.append(1))
        self.assertEqual(len(commits),1)

    def test_host_requires_exact_before_after_corpus_and_physical_receipt(self):
        source=(HERE/"run-silverblue-storage.sh").read_text()
        snippet=re.search(r"<<'HIGH_RESULT'\n(.*?)\nHIGH_RESULT\n",source,re.S)[1]
        identity={"fsid":"fixture","mountId":15}
        w={**identity,"metadataUsed":241591911,"metadataTotal":268435456,"dataUsed":1,"dataTotal":1024*MIB+1,
           "physicalUnallocated":MIB,"deviceSize":8*1024*MIB}
        c={**identity,"attributes":20,"sha256":"a"*64}
        h={**identity,"beforeBytes":MIB,"afterBytes":2*MIB,"deltaBytes":MIB,"completedGroups":1,"capacityOutcome":"gained"}
        r={"helper":h,"independentBefore":MIB,"independentAfter":2*MIB,"fixtureDeviceBytes":8*1024*MIB,
           "classBefore":{"metadata":{"bytes_used":w["metadataUsed"],"total_bytes":w["metadataTotal"]},
                          "data":{"bytes_used":1,"total_bytes":1024*MIB+1}}}
        before={**w,**c,"stage":"before"}
        after={**w,**c,"stage":"after","physicalUnallocated":2*MIB}
        entries=[("STORAGE_VM_HIGH_METADATA_WITNESS // ",w),("STORAGE_VM_RECEIPT // high-metadata ",r),
                 ("STORAGE_VM_HIGH_METADATA_CORPUS // ",c),("STORAGE_VM_HIGH_METADATA_CORPUS_VERIFIED // ",before),
                 ("STORAGE_VM_HIGH_METADATA_CORPUS_VERIFIED // ",after)]
        def execute(entries):
            with tempfile.TemporaryDirectory() as temp:
                path=pathlib.Path(temp)/"guest.log"
                path.write_text("\n".join(prefix+json.dumps(row) for prefix,row in entries))
                with patch.object(sys,"argv",["witness",str(path)]),contextlib.redirect_stdout(io.StringIO()) as out:
                    exec(compile(snippet,"<host strict witness>","exec"),{})
                    return out.getvalue()
        self.assertIn("STORAGE_VM_HOST_HIGH_METADATA_RECEIPT",execute(entries))
        with self.assertRaises(AssertionError):execute(entries[:-1])
        with self.assertRaises(AssertionError):execute([*entries[:-1],(entries[-1][0],{**after,"sha256":"b"*64})])
        with self.assertRaises(AssertionError):execute([(entries[0][0],{**w,"metadataUsed":241591910}),*entries[1:]])
        with self.assertRaises(AssertionError):execute([*entries[:-1],(entries[-1][0],{**after,"physicalUnallocated":MIB})])

    def test_separate_vm_and_single_unchanged_action(self):
        guest=(HERE/"guest-storage-cycle.sh").read_text()
        host=(HERE/"run-silverblue-storage.sh").read_text()
        workflow=(ROOT/".github/workflows/cpuplus-storage-reclaim-package-native.yml").read_text()
        self.assertIn("PASTORCI-META-v1",guest)
        self.assertIn("PASTORCI-NEAR-v1",host)
        self.assertIn("profile: high-metadata",workflow)
        self.assertIn("check: disposable-kernel-vm",workflow)
        self.assertIn("check: disposable-high-metadata-vm",workflow)
        self.assertIn("fail-fast: false",workflow)
        self.assertIn("READ_ONLY_AND_UNMOUNTED_TARGET_REFUSED",host)
        self.assertIn("REAL_ATOMIC_ROLLBACK_REMOVED_PACKAGE_AND_POLICY",host)
        self.assertIn("NO_STRICT_HIGH_METADATA_RECLAIM_PROOF; ROLLBACK_RECEIPT_PRESERVED",host)
        self.assertIn("run_phase installed HIGH_METADATA_RETIREMENT_STAGE_REACHED 1100 1",host)
        self.assertLess(host.index("run_phase rollback REAL_ATOMIC_ROLLBACK_REMOVED_PACKAGE_AND_POLICY"),host.index("NO_STRICT_HIGH_METADATA_RECLAIM_PROOF"))
        self.assertIn("HIGH_METADATA_READONLY_REMOUNT_REFUSED",guest)
        near=guest[guest.index("  near_allocated()"):guest.index("  # Retire the ordinary target")]
        self.assertLess(near.index('prepare "$fixture" "$fsid" "$mid"'),near.index('rm -- "${scratch[$j]}"'))
        self.assertLess(near.index('verify-before "$fixture" "$fsid" "$mid" || fail "META_CORPUS_CHANGED_BEFORE_RECLAIM"'),near.index("check_reclaim high-metadata"))
        self.assertEqual(near.count("check_reclaim high-metadata"),1)
        self.assertIn("HIGH_METADATA_RETAINED_CHECKSUMS_VERIFIED",near)
        check=guest[guest.index("  check_reclaim()"):guest.index("  # Fresh mkfs")]
        self.assertEqual(check.count('"$helper" reclaim-empty-data'),1)
        self.assertLess(check.index('witness "$fixture" "$fsid" "$mid"'),check.index('"$helper" reclaim-empty-data'))
        self.assertIn('r["completedGroups"]>0 and delta>0',check)
        pressure=(HERE/"metadata-pressure.py").read_text()
        self.assertNotIn('BALANCE_START',pressure)
        self.assertNotIn('authorized_reclaim',pressure)
        self.assertNotIn('filesystem resize',pressure)
        self.assertNotIn('balance start',pressure)
        self.assertIn('os.XATTR_CREATE',pressure)
        self.assertIn('MAX_ATTRIBUTES = 40000',pressure)


if __name__=="__main__":
    unittest.main()
