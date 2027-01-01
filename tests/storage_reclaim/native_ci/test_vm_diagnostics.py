#!/usr/bin/env python3
"""CI harness source contracts and the QMP observation protocol (no real VM)."""
import contextlib
import io
import json
import os
import pathlib
import re
import subprocess
import sys
import types
import unittest
from unittest.mock import patch

ROOT=pathlib.Path(__file__).resolve().parents[3]
RUNNER=ROOT/"tests/storage_reclaim/native_ci/run-silverblue-storage.sh"
GUEST=ROOT/"tests/storage_reclaim/native_ci/guest-storage-cycle.sh"
WORKFLOW=ROOT/".github/workflows/cpuplus-storage-reclaim-package-native.yml"

class Diagnostics(unittest.TestCase):
    def test_phase_and_persistent_evidence(self):
        runner=RUNNER.read_text()
        guest=GUEST.read_text()
        workflow=WORKFLOW.read_text()
        self.assertIn('run_phase initial REAL_PENDING_ATOMIC_LOCAL_RPM 650 0',runner)
        self.assertIn('run_phase installed READ_ONLY_AND_UNMOUNTED_TARGET_REFUSED 700 1',runner)
        self.assertIn('run_phase rollback REAL_ATOMIC_ROLLBACK_REMOVED_PACKAGE_AND_POLICY 300 0',runner)
        self.assertIn('-device virtio-blk-pci,drive=bootdisk,bootindex=1 -boot strict=on',runner)
        self.assertIn('-serial "file:$console" -serial "file:$qualification"',runner)
        self.assertIn('local console="$evidence/$phase-console.log" qualification="$evidence/$phase-qualification.log"',runner)
        self.assertIn('>"$evidence/$phase-qemu.log" 2>&1',runner)
        self.assertIn('n >= 150',runner)
        self.assertIn('STORAGE_VM_BOOT_ENTRY //',runner)
        self.assertIn('STORAGE_VM_ENTRY // qualification service started',runner)
        self.assertIn('STORAGE_VM_GUEST_SCRIPT_ENTRY',guest)
        self.assertIn('exec >/dev/ttyS1 2>&1',guest)
        self.assertNotIn('systemctl reboot --no-block',guest)
        self.assertIn('STORAGE_VM_PASS // ROLLBACK_STAGED',guest)
        self.assertIn('REAL_POPULATED_EMPTY_ONLY_POSITIVE_CAPACITY',runner)
        self.assertIn('NO_POSITIVE_POPULATED_RECLAIM_PROOF',runner)
        self.assertIn('storage-vm-evidence,dst=/evidence',workflow)
        self.assertIn('name: storage-silverblue-native-evidence',workflow)
        self.assertIn('if: always()',workflow)

    def test_real_qmp_client_protocol_against_mock(self):
        source=RUNNER.read_text()
        snippet=re.search(r"python3 - .*? <<'PY' \|\| true\n(.*?)\nPY\n",source,re.S)
        self.assertIsNotNone(snippet)
        seen=[]
        class Stream:
            def __init__(self):
                self.replies=[b'{"QMP":{"version":{}}}\n']
            def readline(self):
                return self.replies.pop(0)
            def write(self,raw):
                request=json.loads(raw)
                seen.append(request)
                # Unsolicited QMP event must not be mistaken for a reply.
                self.replies.append(b'{"event":"RESUME"}\n')
                answer={"status":"running"} if request["execute"]=="query-status" else {}
                self.replies.append(json.dumps({"return":answer}).encode()+b"\n")
            def flush(self): pass
        class Sock:
            def settimeout(self,seconds):
                assert seconds==5
            def connect(self,path):
                assert path=="/tmp/mock.qmp"
            def makefile(self,mode):
                assert mode=="rwb"
                return Stream()
        mod=types.SimpleNamespace(socket=lambda _:Sock(),AF_UNIX=1)
        sink=io.StringIO()
        with patch.dict(sys.modules,{"socket":mod}),patch.object(sys,"argv",["fixture","/tmp/mock.qmp","/tmp/mock.ppm"]),contextlib.redirect_stdout(sink):
            exec(compile(snippet[1],"<qmp mock>","exec"),{})
        self.assertEqual([x["execute"] for x in seen],["qmp_capabilities","query-status","query-block","screendump"])
        self.assertEqual(seen[-1]["arguments"],{"filename":"/tmp/mock.ppm"})
        self.assertIn('{"query-status": {"return": {"status": "running"}}}',sink.getvalue())

    def test_preserve_first_helper_refusal_and_readonly_witness(self):
        guest=GUEST.read_text()
        match=re.search(r"<<'GUARD_WITNESS'\n(.*?)\nGUARD_WITNESS\n",guest,re.S)
        self.assertIsNotNone(match)
        source=match[1]
        self.assertNotIn('scope["BALANCE_START"]',source)
        self.assertNotIn('scope["authorized_reclaim"]',source)
        check=guest[guest.index("  check_reclaim() {"):guest.index("  # Fresh mkfs")]
        self.assertEqual(check.count('"$helper" reclaim-empty-data'),1)
        self.assertLess(check.index("STORAGE_VM_HELPER_RECEIPT"),check.index("REAL_KERNEL_RECLAIM_REFUSED_"))
        self.assertIn('guard_witness "$label-after-refusal"',check)
        self.assertIn("STORAGE_VM_CLASS_RECEIPT",check)
        self.assertIn("POPULATED_BALANCE_DID_NOT_GAIN_SPACE",check)
        # Exercise the exact witness source without opening a real fd or
        # requesting any kernel mutation. Idle returns ENOTCONN as on 6.19.10.
        import errno,struct
        fsid="aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee"
        mid=71
        requests=[]
        status,devinfo=0x84009422,0xd000941e
        def ioctl(fd,command,buf,mutate):
            requests.append(command)
            self.assertEqual(fd,42)
            if command==status:
                raise OSError(errno.ENOTCONN,"idle fixture")
            if command==devinfo:
                self.assertEqual(struct.unpack_from("=Q",buf)[0],1)
                struct.pack_into("=Q16sQQ",buf,0,1,b"\0"*16,8388608,9437184)
                return 0
            self.fail("Unexpected ioctl in read-only witness")
        fake_scope={
            "installed":lambda:True,"mounted":lambda mount,id:True,
            "fs_identity":lambda fd:(fsid,1,1),"mount_id":lambda fd:mid,
            "BALANCE_STATUS":status,"SIZE":1024,"DEV_INFO":devinfo,
            "unallocated":lambda fd,fsid,max_id,count:1048576,
        }
        def opened(path,encoding="ascii"):
            if path.endswith("metadata/flags"): return io.StringIO("4\n")
            if path.endswith("data/flags"): return io.StringIO("1\n")
            if path.endswith("data/bytes_used"): return io.StringIO("32768\n")
            if path.endswith("exclusive_operation"): return io.StringIO("none\n")
            if path.endswith("/missing"): return io.StringIO("0\n")
            self.fail("Unexpected read: "+path)
        fake_os=types.SimpleNamespace(geteuid=lambda:0,open=lambda path,flags:42,
            O_RDONLY=0,O_DIRECTORY=2,O_NOFOLLOW=4,O_CLOEXEC=8,
            close=lambda fd:None,fstatvfs=lambda fd:types.SimpleNamespace(f_flag=0),
            listdir=lambda path:["1"],path=types.SimpleNamespace(realpath=lambda path:path))
        modules={"os":fake_os,"fcntl":types.SimpleNamespace(ioctl=ioctl),
                 "runpy":types.SimpleNamespace(run_path=lambda *args,**kwargs:fake_scope)}
        out=io.StringIO()
        with patch.dict(sys.modules,modules),patch("builtins.open",side_effect=opened), \
             patch.object(sys,"argv",["witness","/usr/libexec/post-apollo-btrfs-reclaim","/mnt/fixture",fsid,str(mid),"fresh-before"]), \
             contextlib.redirect_stdout(out):
            exec(compile(source,"<guard witness fixture>","exec"),{})
        rows={r["stage"]:r for line in out.getvalue().splitlines()
              if line.startswith("STORAGE_VM_GUARD // ")
              for r in [json.loads(line.removeprefix("STORAGE_VM_GUARD // "))]}
        self.assertEqual(rows["pinned-mount-id"]["value"],71)
        self.assertEqual(rows["metadata-flags"]["value"],"4")
        self.assertEqual(rows["balance-status"]["errno"],errno.ENOTCONN)
        self.assertEqual(rows["dev-info-1"]["value"]["totalBytes"],9437184)
        self.assertEqual(rows["exact-helper-unallocated"]["value"],1048576)
        self.assertEqual(requests,[status,devinfo])

    def test_kernel_mount_identity_not_alias(self):
        guest=GUEST.read_text()
        snippet=re.search(r"<<'CANONICAL_MOUNT'\n(.*?)\nCANONICAL_MOUNT\n",guest,re.S)
        self.assertIsNotNone(snippet)
        alias="/mnt/postapollo-storage-ci-volume"
        canonical="/var/mnt/postapollo-storage-ci-volume"
        row="332 27 0:61 / "+canonical+" rw,relatime - btrfs /dev/vdb rw,ssd,space_cache=v2"
        def read(path,**kwargs):
            self.assertEqual(path,"/proc/self/mountinfo")
            return io.StringIO("27 1 8:1 / / rw - ext4 /dev/vda rw\n"+row+"\n")
        def resolved(path):
            return canonical if path==alias else path
        out,err=io.StringIO(),io.StringIO()
        with patch("builtins.open",side_effect=read),patch("os.path.realpath",side_effect=resolved), \
             patch.object(sys,"argv",["fixture",alias,"332","/dev/vdb"]), \
             contextlib.redirect_stdout(out),contextlib.redirect_stderr(err):
            exec(compile(snippet[1],"<literal mount row fixture>","exec"),{})
        self.assertEqual(out.getvalue().strip(),canonical)
        receipt=json.loads(err.getvalue().removeprefix("STORAGE_VM_MOUNT_RECEIPT // "))
        self.assertEqual(receipt["requested"],alias)
        self.assertEqual(receipt["target"],canonical)
        self.assertEqual(receipt["resolved"],canonical)
        self.assertEqual(receipt["mountId"],332)
        self.assertEqual(receipt["mountInfo"],row)
        # Evaluate the actual production guard against the exact same row.
        # Importing definitions only cannot execute the installed helper.
        import runpy
        helper=runpy.run_path(str(ROOT/"scripts/post-apollo-btrfs-reclaim"),run_name="mount_guard_fixture")
        with patch("builtins.open",side_effect=read):
            self.assertTrue(helper["mounted"](canonical,332))
            self.assertFalse(helper["mounted"](alias,332))
            self.assertFalse(helper["mounted"](canonical,333))
        self.assertIn('nochange stale-target "$helper" reclaim-empty-data "$refused_alias" "$fsid" "$mid"',guest)
        self.assertIn("CANONICAL_MOUNT_AND_ALIAS_REFUSAL",RUNNER.read_text())

    def test_committed_group_witness_requires_empty_and_populated_data(self):
        guest=GUEST.read_text()
        snippet=re.search(r"<<'GROUP_WITNESS'\n(.*?)\nGROUP_WITNESS\n",guest,re.S)
        self.assertIsNotNone(snippet)
        text_rows=(
          "item 0 key (100 BLOCK_GROUP_ITEM 8388608) itemoff 0 itemsize 24\n"
          "\tblock group used 0 chunk_objectid 256 flags DATA|single\n"
          "item 1 key (200 BLOCK_GROUP_ITEM 8388608) itemoff 0 itemsize 24\n"
          "\tblock group used 1048576 chunk_objectid 256 flags DATA|single\n"
          "item 2 key (300 BLOCK_GROUP_ITEM 8388608) itemoff 0 itemsize 24\n"
          "\tblock group used 0 chunk_objectid 256 flags METADATA|DUP\n")
        def run(rows):
            sink=io.StringIO()
            with patch("builtins.open",side_effect=lambda path,**kw:io.StringIO(rows if path=="extent" else "")), \
                 patch.object(sys,"argv",["witness","extent","bg"]),contextlib.redirect_stdout(sink):
                with self.assertRaises(SystemExit) as out:
                    exec(compile(snippet[1],"<group fixture>","exec"),{})
            return out.exception.code,json.loads(sink.getvalue().removeprefix("STORAGE_VM_GROUP_WITNESS // "))
        rc,receipt=run(text_rows)
        self.assertEqual(rc,0)
        self.assertEqual([r["start"] for r in receipt["emptyDataGroups"]],[100])
        rc,_=run(text_rows.replace("used 0 chunk_objectid 256 flags DATA","used 1 chunk_objectid 256 flags DATA"))
        self.assertEqual(rc,1)
        rc,_=run(text_rows.replace("used 1048576","used 0"))
        self.assertEqual(rc,1)
        self.assertIn("NO_VERIFIED_EMPTY_ALLOCATED_GROUP_IN_POPULATED_FIXTURE",guest)
        self.assertIn("FRESH_ZERO_DATA_GUARD_REFUSED",guest)

    def test_near_allocated_witness_is_not_a_production_threshold(self):
        guest=GUEST.read_text()
        check=re.search(r"<<'NEAR_WITNESS'\n(.*?)\nNEAR_WITNESS\n",guest,re.S)
        recheck=re.search(r"<<'NEAR_RECHECK'\n(.*?)\nNEAR_RECHECK\n",guest,re.S)
        self.assertIsNotNone(check)
        self.assertIsNotNone(recheck)
        def run(source,physical,used,total):
            classes={"data":{"bytes_used":used,"total_bytes":total},
                     "metadata":{"bytes_used":91,"total_bytes":100}}
            with patch.object(sys,"argv",["witness",str(physical),json.dumps(classes)]), \
                 contextlib.redirect_stdout(io.StringIO()):
                with self.assertRaises(SystemExit) as result:
                    exec(compile(source[1],"<near witness>","exec"),{})
            return result.exception.code
        for source in (check,recheck):
            self.assertEqual(run(source,1048576,1,1073741825),0)
            self.assertEqual(run(source,1048577,1,1073741825),1)
            self.assertEqual(run(source,1048576,0,1073741825),1)
            self.assertEqual(run(source,1048576,2,1073741825),1)
        self.assertEqual(guest.count("check_reclaim near-allocated"),1)
        self.assertIn("NEAR_ALLOCATED_NO_COMMITTED_EMPTY_DATA_GROUP",guest)
        self.assertIn("NEAR_ALLOCATED_PRECONDITION_DISAPPEARED",guest)
        self.assertIn("NEAR_ALLOCATED_RETAINED_CHECKSUMS_VERIFIED",RUNNER.read_text())
        self.assertIn("REAL_NEAR_ALLOCATED_EMPTY_ONLY_POSITIVE_CAPACITY",RUNNER.read_text())

    def test_fresh_prefix_preparation_never_relocates_or_retries(self):
        guest=GUEST.read_text()
        runner=RUNNER.read_text()
        def extract(name):
            return re.search(r"<<'"+name+r"'\n(.*?)\n"+name+r"\n",guest,re.S)[1]
        def invoke(source,*args):
            sink=io.StringIO()
            with patch.object(sys,"argv",["fixture",*map(str,args)]),contextlib.redirect_stdout(sink):
                try:
                    exec(compile(source,"<prefix fixture>","exec"),{})
                except (AssertionError,SystemExit) as result:
                    return getattr(result,"code",1),sink.getvalue().strip()
            return 0,sink.getvalue().strip()
        MiB=1048576
        original={"extents":[[1,21*MiB,21*MiB,16*MiB],[1,37*MiB,30*MiB,512*MiB],[1,549*MiB,500*MiB,8*MiB]],"lastEnd":557*MiB}
        self.assertEqual(invoke(extract("PREFIX_CAP"),json.dumps(original),8192*MiB),(0,str(558*MiB)))
        gap=json.loads(json.dumps(original));gap["extents"][1][1]+=MiB
        self.assertNotEqual(invoke(extract("PREFIX_CAP"),json.dumps(gap),8192*MiB)[0],0)
        filled={"extents":[[1,MiB,1000*MiB,20*MiB],*original["extents"]]}
        self.assertEqual(invoke(extract("PREFIX_WITNESS"),json.dumps(original),json.dumps(filled))[0],0)
        self.assertNotEqual(invoke(extract("PREFIX_WITNESS"),json.dumps(original),json.dumps(original))[0],0)
        moved=json.loads(json.dumps(filled));moved["extents"][1][2]+=MiB
        self.assertEqual(invoke(extract("PREFIX_WITNESS"),json.dumps(original),json.dumps(moved))[0],2)
        self.assertIn("serial=PASTORCI-NEAR-v1",runner)
        self.assertIn("STORAGE_VM_PASS // FRESH_PREFIX_RETAINED_EXACT_EXTENTS_AND_GROW",runner)
        self.assertIn('[[ "$dev" == /dev/vdc',guest)
        self.assertIn('[[ "$inv" == "$capped" ]]',guest)
        self.assertIn('[[ "$grown" == "$filled" ]]',guest)
        self.assertIn('sha256sum -c --status "$store/near-prefix.sha256"',guest)
        self.assertEqual(guest.count('check_reclaim near-allocated'),1)

    def test_fixture_tail_alignment_requires_complete_unchanged_physical_inventory(self):
        import struct
        guest=GUEST.read_text()
        extract=lambda name: re.search(r"<<'"+name+r"'\n(.*?)\n"+name+r"\n",guest,re.S)[1]
        witness,planner=extract("DEV_EXTENTS"),extract("TAIL_PLAN")
        code={"__name__":"readonly_fixture"}
        exec(compile(witness,"<typed device extent witness>","exec"),code)
        size=8589934592
        free=22020096
        allocated=size-free
        target=allocated+1048576
        split=536870912
        original=[(1,1048576,1234,split),(1,1048576+split,4321,allocated-split)]
        def read(pages):
            calls=[]
            def ioctl(fd,command,buf,mutate):
                self.assertEqual((fd,command,mutate),(42,0xc0709411,True))
                key=struct.unpack_from("=7Q4I4Q",buf)
                self.assertEqual(key[:3],(4,1,1))
                self.assertEqual(key[4:10],((1<<64)-1,0,(1<<64)-1,204,204,16))
                self.assertEqual(struct.unpack_from("=Q",buf,104)[0],16384)
                calls.append(key[3])
                if not pages: self.fail("unbounded or unexpected read")
                page=pages.pop(0)
                struct.pack_into("=I",buf,64,len(page))
                pos=112
                for devid,start,logical,length,key_type,item_len,tree,obj in page:
                    struct.pack_into("=QQQII",buf,pos,100,devid,start,key_type,item_len)
                    struct.pack_into("<4Q",buf,pos+32,tree,obj,logical,length)
                    pos+=80
            rows=code["read_extents"](42,ioctl)
            return rows,calls
        def typed(row):
            return (*row,204,48,3,256)
        rows,calls=read([[typed(original[0])],[typed(original[1])],[]])
        self.assertEqual(rows,original)
        self.assertEqual(calls,[0,1048577,1048576+split+1])
        inventory=code["checked_inventory"](rows,allocated,size)
        self.assertEqual(inventory["lastEnd"],target)
        def plan(inv,classes=None):
            sink=io.StringIO()
            classes=classes or {"data":{"disk_total":allocated}}
            with patch.object(sys,"argv",["fixture",str(size),str(free),json.dumps(classes),json.dumps(inv)]), \
                 contextlib.redirect_stdout(sink):
                exec(compile(planner,"<fixture tail plan>","exec"),{})
            return int(sink.getvalue())
        self.assertEqual(plan(inventory),target)
        # A gap inside the used address range cannot count as free tail.
        shifted=[(d,start+1048576,logical,length) for d,start,logical,length in rows]
        with self.assertRaises(AssertionError):plan(code["checked_inventory"](shifted,allocated,size))
        with self.assertRaises(ValueError):code["checked_inventory"]([(2,1048576,1234,allocated)],allocated,size)
        with self.assertRaises(ValueError):code["checked_inventory"](rows,allocated-4096,size)
        with self.assertRaises(ValueError):read([[typed(original[0])],[typed(original[0])]])
        with self.assertRaises(ValueError):read([[(1,1048576,1234,allocated,216,48,3,256)]])
        with self.assertRaises(ValueError):read([[(1,1048576,1234,allocated,204,47,3,256)]])
        with self.assertRaises(AssertionError):plan(inventory,{"data":{"disk_total":allocated-4096}})
        self.assertEqual(guest.count('btrfs filesystem resize "1:$target" "$fixture"'),1)
        self.assertIn('"$inventory" != "$refreshed"',guest)
        self.assertIn('NEAR_ALIGNMENT_WRONG_FIXTURE',guest)
        self.assertIn('if ((aligned && witness_ok))',guest)
        self.assertIn('int(sys.argv[9])==int(sys.argv[10])==device_bytes',guest)
        self.assertIn('STORAGE_VM_NEAR_EXTENT_WITNESS_FAIL',guest)
        self.assertNotIn("BALANCE_START",witness)
        self.assertNotIn("authorized_reclaim",witness)
        self.assertNotIn("dump-tree",witness)

    def test_workstation_guard(self):
        env=dict(os.environ)
        for key in ("GITHUB_ACTIONS","RUNNER_ENVIRONMENT","GITHUB_ACTOR","POST_APOLLO_STORAGE_VM_CI_ONLY"):
            env.pop(key,None)
        completed=subprocess.run(["bash",str(RUNNER),"/tmp","/tmp"],env=env,capture_output=True,text=True,timeout=10)
        self.assertEqual(completed.returncode,78)
        self.assertIn("DISPOSABLE_GITHUB_ACTOR_REQUIRED",completed.stdout)

if __name__=="__main__":
    unittest.main()
