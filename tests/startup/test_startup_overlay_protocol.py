#!/usr/bin/python3
"""Private kernel-peer/readiness tests; NO display, application, or network."""
import importlib.util
import os
from pathlib import Path
import socket
import subprocess
import sys
import tempfile
import time
import unittest

ROOT=Path(__file__).resolve().parents[2]
HELPER=ROOT/"scripts/startup_overlay.py"
spec=importlib.util.spec_from_file_location("overlay", HELPER)
overlay=importlib.util.module_from_spec(spec)
spec.loader.exec_module(overlay)


class StartupIdentity(unittest.TestCase):
    def test_only_original_child_and_token_unlock(self):
        with tempfile.TemporaryDirectory() as tmp, socket.socket(socket.AF_UNIX,socket.SOCK_SEQPACKET) as listener:
            endpoint=tmp+"/ready"
            listener.bind(endpoint)
            listener.listen(4)
            listener.setblocking(False)
            def env(token):
                return {overlay.TOKEN:token,overlay.ENDPOINT:endpoint,"PATH":"/usr/bin:/bin"}
            command=[sys.executable,str(HELPER),"--ready"]
            launcher="import subprocess,sys; sys.exit(subprocess.call(sys.argv[1:]))"

            def await_pending():
                import select
                self.assertTrue(select.select([listener],[],[],2)[0],"helper never connected")

            with subprocess.Popen([sys.executable,"-c","import time; time.sleep(.65)"]) as wrong_owner:
                with subprocess.Popen(command,env=env("launch-local")) as outsider:
                    await_pending()
                    self.assertFalse(overlay.verified_stage(listener,"launch-local",wrong_owner,("READY",)))
                    self.assertEqual(outsider.wait(timeout=2),1,"same UID isn't target custody")

            with subprocess.Popen([sys.executable,"-c",launcher,*command],env=env("other-token")) as wrong:
                await_pending()
                self.assertFalse(overlay.verified_stage(listener,"launch-local",wrong,("READY",)))
                self.assertEqual(wrong.wait(timeout=2),1)

            with subprocess.Popen([sys.executable,"-c",launcher,*command],env=env("launch-local")) as early:
                await_pending()
                self.assertFalse(overlay.verified_stage(listener,"launch-local",early,("CONFIGURED",)))
                self.assertEqual(early.wait(timeout=2),1,"READY cannot jump ahead of ordered proof")
            for flag, stage in overlay.FLAGS.items():
                command = [sys.executable, str(HELPER), flag]
                with subprocess.Popen([sys.executable,"-c",launcher,*command],env=env("launch-local")) as actual:
                    await_pending()
                    self.assertEqual(overlay.verified_stage(listener,"launch-local",actual,(stage,)), stage)
                    self.assertEqual(actual.wait(timeout=2),0)
        self.assertEqual(list(overlay.STAGES[1]), ["TOP_FRAME", "DOCK_FRAME"])
        self.assertEqual([next(iter(stage.values()))[0] for stage in overlay.STAGES],[45,75,100])
        self.assertIn("Loading Bottom Dock", overlay.STAGES[1]["TOP_FRAME"][1])
        self.assertIn("Loading Top Bar", overlay.STAGES[1]["DOCK_FRAME"][1])
        self.assertEqual(overlay.COMPLETE_VISIBLE_MS, 220)

    def test_disclosure_requests_both_pointer_events_without_keyboard_focus(self):
        source = HELPER.read_text()
        self.assertIn("area.add_events(Gdk.EventMask.BUTTON_PRESS_MASK | Gdk.EventMask.BUTTON_RELEASE_MASK)", source)
        self.assertIn("Layer.set_keyboard_mode(win,Layer.KeyboardMode.NONE)", source)
        self.assertIn("POCKET if expanded else DISCLOSE", source)

    def test_diagnostic_durations_and_incomplete_rows(self):
        report = overlay.StartupReport(1_000_000_000)
        self.assertEqual([r[2] for r in report.rows(1_010_000_000)],
                         ["RUNNING", "WAITING", "WAITING", "WAITING"])
        report.note("spawn", 1_040_000_000)
        report.note("CONFIGURED", 2_040_000_000)
        report.note("DOCK_FRAME", 2_540_000_000)
        self.assertEqual([r[2:] for r in report.rows(3_040_000_000)],
                         [("100%", .04), ("100%", 1.0), ("RUNNING", 1.0), ("100%", .5)])
        report.note("READY", 3_040_000_000)
        self.assertEqual([r[2:] for r in report.rows(9_040_000_000)],
                         [("100%", .04), ("100%", 1.0), ("100%", 1.0), ("100%", .5)])
        timeout = overlay.StartupReport(0)
        timeout.note("spawn", 100_000_000)
        timeout.abort(2_000_000_000)
        timeout.note("CONFIGURED", 3_000_000_000)
        self.assertEqual([r[2:] for r in timeout.rows(8_000_000_000)],
                         [("100%", .1), ("NOT VERIFIED", 1.9), ("NOT STARTED", None), ("NOT STARTED", None)])

    def test_ordinary_shell_does_not_load_witness(self):
        shell=(ROOT/"shell.qml").read_text()
        self.assertIn('active: !!Quickshell.env("POST_APOLLO_STARTUP_TOKEN")',shell)
        self.assertIn('source: active ? Qt.resolvedUrl("components/StartupReadinessWitness.qml") : ""',shell)
        qs_witness=(ROOT/"components/StartupReadinessWitness.qml").read_text()
        self.assertEqual(qs_witness.count("function onFrameSwapped()"),2)
        self.assertIn("topPainted && bottomPainted",qs_witness)
    def test_appearance_matches_toast_source(self):
        path = ROOT/"scripts/startup_overlay_visual.py"
        spec = importlib.util.spec_from_file_location("appearance", path)
        appearance = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(appearance)
        popup = (ROOT/"modules/Notifications.qml").read_text()
        self.assertEqual(appearance.SIZE, (444,164))
        self.assertEqual(appearance.MARGINS, (2,3))
        self.assertEqual(appearance.CARD, (12,2,420,150))
        self.assertEqual(appearance.DISCLOSE, (321,10,78,23))
        self.assertEqual(appearance.POCKET, (12,2,420,335))
        self.assertIn("implicitWidth: 444", popup)
        self.assertIn("implicitHeight: 164", popup)
        self.assertIn("closeGlowSpread: 4", popup)
        self.assertIn("closeGlowOpacity: 0.55", popup)
        self.assertIn("wideGlowSpread: 12", popup)
        self.assertIn("wideGlowOpacity: 0.14", popup)
        palette=appearance.palette(ROOT)
        for name, hex_color in appearance.DEFAULT_INK.items():
            self.assertEqual(palette[name], tuple(int(hex_color[i:i+2],16) / 255
                                                  for i in (1,3,5)))


if __name__=="__main__":
    unittest.main()
