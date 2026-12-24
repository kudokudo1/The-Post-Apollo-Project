#!/usr/bin/env python3
"""Test-only synthetic silent PCM source for the actual capture worker."""
import os, subprocess, sys
from pathlib import Path
from unittest.mock import patch
# The launcher passes an immutable isolated repo root, not user input.
sys.path.insert(0, str(Path(os.environ['PA_PROVISIONAL_REPO'])/'scripts/audio'))
import hifi_record_take as take

# Only the exact synthetic serial can record; never touch PipeWire.
if any(arg in sys.argv for arg in ('--mic-record','--mic-memo','--record-patch')):
    raise SystemExit(65)
if '--serial' in sys.argv and sys.argv[sys.argv.index('--serial')+1]!='11':
    raise SystemExit(65)
real_popen=subprocess.Popen

def popen(argv,**kwargs):
    if argv[0]=='/usr/bin/pw-cat':
        return real_popen([sys.executable,'-c','import os,time\nwhile True: os.write(1,bytes(960*4));time.sleep(.02)'],**kwargs)
    return real_popen(argv,**kwargs)

with patch.object(take,'nodes',return_value=[]), patch.object(take,'exact_playback',return_value=7), patch.object(take,'linked',return_value=True), patch.object(subprocess,'Popen',side_effect=popen):
    raise SystemExit(take.main())
