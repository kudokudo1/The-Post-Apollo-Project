#!/usr/bin/env python3
"""Run the exact bridge executable in an ephemeral, synthetic environment."""
import json
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory
import unittest
import wave

REPO = Path(__file__).resolve().parents[2]
BRIDGE = REPO / "scripts/media/desktop_media_bridge.py"
sys.path.insert(0, str(REPO / "scripts/audio"))
from hifi_record_take import take_identity


class DesktopMediaBridgeTest(unittest.TestCase):
    def setUp(self):
        self.temp = TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.data = self.root / "quickshell-data"
        self.state = self.root / "state"
        self.takes = self.data / "hi-fi-takes"
        self.takes.mkdir(mode=0o700, parents=True)
        self.folder = self.root / "Authorized folder"
        self.folder.mkdir()
        self.env = {"HOME": str(self.root), "XDG_STATE_HOME": str(self.state),
                    "POST_APOLLO_QS_DATA_DIR": str(self.data)}
        self.display = {"output":"DP-1","screenWidth":1600,"screenHeight":900}
        self.pose = {**self.display, "x": 300.5, "y": 412}

    def call(self, request=None, *, raw=None, argv=(), env=None):
        result = subprocess.run([sys.executable, "-B", str(BRIDGE), *argv],
                                input=raw if raw is not None else json.dumps(request) + "\n",
                                text=True, capture_output=True, timeout=3,
                                env=self.env if env is None else env)
        self.assertEqual(result.stderr, "")
        return result.returncode, json.loads(result.stdout)

    def test_explicit_round_trip_and_forget(self):
        target = self.takes / "Hi-Fi Take 2026-01-01 071503 a1234567.wav"
        with wave.open(str(target), "wb") as sample:
            sample.setparams((1, 2, 48000, 0, "NONE", "not compressed"))
            sample.writeframes(b"\0" * 256)
        target.chmod(0o600)
        original = target.read_bytes()
        code, tape = self.call({"action":"prove-cassette","folder":str(self.folder)})
        self.assertEqual((code, tape["state"]), (0, "verified"))
        self.assertFalse(self.state.exists()) # Prove is read-only.
        take = {"kind":"take", "uri":target.as_uri(), "identity":take_identity(target.lstat())}
        ids = []
        for receipt,size in ((tape["receipt"], .75), (take, 130)):
            code, saved = self.call({"action":"save","receipt":receipt,
                                    "pose":self.pose,"size":size,"savedId":None})
            self.assertEqual((code, saved["state"]), (0, "saved"))
            ids.append(saved["id"])
        code, restored = self.call({"action":"restore","displays":[self.display]})
        self.assertEqual((code, restored["state"]), (0, "restored"))
        self.assertEqual([row["id"] for row in restored["items"]], ids)
        self.assertTrue(all(row["state"]=="ready" and row["pose"]==self.pose for row in restored["items"]))
        self.assertEqual(self.call({"action":"forget","id":ids[0]})[1]["state"], "forgotten")
        self.assertTrue(self.folder.is_dir())
        self.assertEqual(target.read_bytes(), original)

    def test_refuses_unknown_action_oversize_extra_arguments_and_root_override(self):
        restore = {"action":"restore","displays":[self.display]}
        for request in ({"action":"autosave"}, {**restore, "takeRoot":str(self.root)},
                        {"action":"save","receipt":{"kind":"cassette","folder":str(self.folder)},
                         "pose":self.pose,"size":.75,"savedId":None}):
            self.assertEqual(self.call(request), (2, {"state":"refused"}))
        self.assertEqual(self.call(restore,argv=("--data","/tmp")), (2, {"state":"refused"}))
        self.assertEqual(self.call(raw="x"*20000+"\n"), (2, {"state":"refused"}))
        self.assertEqual(self.call(raw=json.dumps(restore)), (2, {"state":"refused"}))
        self.assertEqual(self.call(restore, env={**self.env, "POST_APOLLO_QS_DATA_DIR":"relative"}),
                         (2, {"state":"refused"}))
        self.assertFalse(self.state.exists())

    def test_missing_display_or_changed_cassette_never_rebinds(self):
        _, proof = self.call({"action":"prove-cassette","folder":str(self.folder)})
        _, saved = self.call({"action":"save","receipt":proof["receipt"],"pose":self.pose,
                              "size":.75,"savedId":None})
        ret = self.call({"action":"restore","displays":[{**self.display,"output":"DP-2"}]})[1]
        self.assertEqual(ret["items"], [{"id":saved["id"],"state":"display-unavailable"}])
        (self.folder/"new-title").touch()
        ret = self.call({"action":"restore","displays":[self.display]})[1]
        self.assertEqual(ret["items"], [{"id":saved["id"],"state":"source-changed"}])
        self.folder.rename(self.root/"Old folder")
        self.folder.mkdir()
        ret = self.call({"action":"restore","displays":[self.display]})[1]
        self.assertEqual(ret["items"], [{"id":saved["id"],"state":"source-unavailable"}])


if __name__ == "__main__":
    unittest.main()
