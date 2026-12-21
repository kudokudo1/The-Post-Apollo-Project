"""Synthetic PCM only: never starts PipeWire or opens an audio device."""
import json
import os
from pathlib import Path
import queue
import struct
import subprocess
import sys
import tempfile
import threading
import unittest
import wave

SCRIPT = Path(__file__).resolve().parents[2] / "scripts/audio/hifi_record_take.py"
sys.path.insert(0, str(SCRIPT.parent))
from hifi_record_take import RATE, signed_envelope, take_identity


class DomeWaveform(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.folder = Path(self.tmp.name)

    def test_envelope_keeps_signed_samples_and_order(self):
        self.assertEqual(signed_envelope(struct.pack("<hhhhhh",-23,17,-1,2,4,22)),
                         [[-23,17],[-1,2],[4,22]])
        self.assertEqual(signed_envelope(b""),[])
        self.assertEqual(len(signed_envelope(bytes(4096))),32)

    def test_owned_replay_uses_position_and_exact_identity(self):
        file = self.folder / "Hi-Fi Take 2026-12-21 100000 9876abcd.wav"
        with wave.open(str(file),"wb") as track:
            track.setparams((2,2,RATE,0,"NONE","not compressed"))
            track.writeframes(struct.pack("<hh",-2048,4096)*(RATE//8)
                              + struct.pack("<hh",-12000,6000)*(RATE//5))
        os.chmod(file,0o600)
        ident = take_identity(file.stat())
        requests = f"0\nW 73 10 {ident}\nW 73 150 {ident}\nW 73 10 1:2:3:4:5\n"
        process = subprocess.run([sys.executable,"-B",str(SCRIPT),"--meter-take",file.as_uri(),
                                  "--directory",str(self.folder)],input=requests,text=True,
                                 capture_output=True,timeout=4,check=True)
        legacy, first, later, stale = map(json.loads,process.stdout.splitlines())
        self.assertNotIn("waveform",legacy)
        self.assertNotIn("waveform",stale)
        self.assertEqual((first["position"],first["waveEpoch"]),(10,73))
        self.assertEqual(first["waveform"],[[-2048,4096]]*32)
        self.assertEqual(later["waveform"],[[-12000,6000]]*32)

    def test_real_playhead_finds_short_transient_between_silent_windows(self):
        file = self.folder / "PX-7 Memo 2026-12-21 100500 9876abcd.wav"
        with wave.open(str(file),"wb") as track:
            track.setparams((2,2,RATE,0,"NONE","not compressed"))
            track.writeframes(bytes(100*RATE//1000*4)
                + struct.pack("<hh",-28000,23000)*(25*RATE//1000)
                + bytes(200*RATE//1000*4))
        os.chmod(file,0o600)
        ident = take_identity(file.stat())
        req = "".join(f"W 4 {position} {ident}\n" for position in (0,85,170))
        process = subprocess.run([sys.executable,"-B",str(SCRIPT),"--meter-take",file.as_uri(),
                                  "--directory",str(self.folder)],input=req,text=True,
                                 capture_output=True,timeout=4,check=True)
        before, burst, after = map(json.loads,process.stdout.splitlines())
        self.assertEqual(before["waveform"],[[0,0]]*32)
        self.assertEqual(after["waveform"],[[0,0]]*32)
        self.assertIn([-28000,23000],burst["waveform"])

    def test_existing_capture_loop_reports_only_same_armed_pcm(self):
        process_code = r"""
import hifi_record_take as owner
import subprocess, sys
owner.nodes = lambda: []
owner.exact_playback = lambda *args: "77"
owner.linked = lambda *args, **kwargs: True
real_popen = subprocess.Popen
def fake_popen(args, **kwargs):
    assert args[0] == "/usr/bin/pw-cat", args
    generator = "import os,time,struct; p=struct.pack('<hh',-8123,4097)*960\nwhile True:\n os.write(1,p)\n time.sleep(.02)"
    return real_popen([sys.executable,"-B","-c",generator], **kwargs)
owner.subprocess.Popen = fake_popen
sys.argv = [owner.__file__,"--serial","19","--directory",sys.argv[1]]
raise SystemExit(owner.main())
"""
        with subprocess.Popen([sys.executable,"-B","-c",process_code,str(self.folder)],
                              cwd=SCRIPT.parent,stdin=subprocess.PIPE,stdout=subprocess.PIPE,
                              stderr=subprocess.PIPE,text=True) as proc:
            events = queue.Queue()
            def read():
                for line in proc.stdout:
                    events.put(json.loads(line))
            threading.Thread(target=read,daemon=True).start()
            def until(predicate):
                for _ in range(30):
                    event = events.get(timeout=2)
                    if predicate(event):
                        return event
                raise AssertionError("capture event did not arrive")
            try:
                until(lambda e:e["state"]=="recording")
                legacy = until(lambda e:e["state"]=="level")
                self.assertNotIn("waveform",legacy)
                proc.stdin.write("waveform 17\n")
                proc.stdin.flush()
                trace = until(lambda e:e.get("waveEpoch")==17)
                self.assertTrue(trace["waveform"])
                self.assertTrue(all(pair==[-8123,4097] for pair in trace["waveform"]))
                proc.stdin.write("waveform off\npause\nresume\n")
                proc.stdin.flush()
                until(lambda e:e["state"]=="paused")
                until(lambda e:e["state"]=="recording")
                off = until(lambda e:e["state"]=="level")
                self.assertNotIn("waveform",off)
                proc.stdin.write("stop\n")
                proc.stdin.flush()
                until(lambda e:e["state"]=="saved")
                self.assertEqual(proc.wait(timeout=3),0)
                [take] = list(self.folder.iterdir())
                with wave.open(str(take),"rb") as recorded:
                    self.assertEqual(struct.unpack("<hh",recorded.readframes(1)),(-8123,4097))
                self.assertNotIn("waveform",take.name)
            finally:
                if proc.poll() is None:
                    proc.terminate()


if __name__ == "__main__":
    unittest.main()
