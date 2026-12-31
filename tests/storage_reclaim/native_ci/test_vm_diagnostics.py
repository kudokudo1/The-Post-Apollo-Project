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

    def test_workstation_guard(self):
        env=dict(os.environ)
        for key in ("GITHUB_ACTIONS","RUNNER_ENVIRONMENT","GITHUB_ACTOR","POST_APOLLO_STORAGE_VM_CI_ONLY"):
            env.pop(key,None)
        completed=subprocess.run(["bash",str(RUNNER),"/tmp","/tmp"],env=env,capture_output=True,text=True,timeout=10)
        self.assertEqual(completed.returncode,78)
        self.assertIn("DISPOSABLE_GITHUB_ACTOR_REQUIRED",completed.stdout)

if __name__=="__main__":
    unittest.main()
