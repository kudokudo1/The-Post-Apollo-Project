#!/usr/bin/env python3
"""Verify actual mounted recordings through production exact FD lease."""
import json, subprocess, sys
from pathlib import Path
log,root=map(Path,sys.argv[1:])
row=next(line for line in log.read_text().splitlines() if 'PX7_PROVISIONAL_NATIVE_RECEIPTS ' in line)
receipts=json.loads(row.split('PX7_PROVISIONAL_NATIVE_RECEIPTS ',1)[1])
assert {r['mode'] for r in receipts}=={'aiff','alac','wma2'}
for r in receipts:
    file=Path(r['path']); assert file.is_file()
    lease=root/'scripts/audio/hifi_voice_replay_lease.py'
    proof=json.loads(subprocess.run([sys.executable,'-B',str(lease),str(file.parent),str(file),r['fileIdentity'],r['mode']],input=b'',capture_output=True,check=True).stdout)
    assert (proof['kind'],proof['codec'],proof['format'],proof['identity'])==(r['kind'],r['codec'],r['format'],r['fileIdentity'])
print('PX7_PROVISIONAL_NATIVE_FILES_PASS actual three exact recordings and verified replay leases')
