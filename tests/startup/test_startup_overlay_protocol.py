#!/usr/bin/python3
"""Private kernel-peer/readiness tests; NO display, application, or network."""
import importlib.util
from pathlib import Path
import socket
import subprocess
import sys
import tempfile
import unittest

ROOT=Path(__file__).resolve().parents[2]
HELPER=ROOT/"scripts/startup_overlay.py"
sys.path.insert(0,str(ROOT/"scripts"))
spec=importlib.util.spec_from_file_location("overlay", HELPER)
overlay=importlib.util.module_from_spec(spec)
spec.loader.exec_module(overlay)

S = 1_000_000_000


def load_appearance():
    path = ROOT/"scripts/startup_overlay_visual.py"
    spec = importlib.util.spec_from_file_location("appearance", path)
    appearance = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(appearance)
    return appearance


class StartupIdentity(unittest.TestCase):
    def test_only_original_child_and_token_unlock(self):
        with tempfile.TemporaryDirectory() as tmp, socket.socket(socket.AF_UNIX,socket.SOCK_SEQPACKET) as listener:
            endpoint=tmp+"/ready"
            listener.bind(endpoint)
            listener.listen(4)
            listener.setblocking(False)
            def env(token):
                return {overlay.TOKEN:token,overlay.ENDPOINT:endpoint,"PATH":"/usr/bin:/bin"}
            command=[sys.executable,str(HELPER),"--state","1","50","25"]
            launcher="import subprocess,sys; sys.exit(subprocess.call(sys.argv[1:]))"

            def await_pending():
                import select
                self.assertTrue(select.select([listener],[],[],3)[0],"helper never connected")

            self.assertIsNone(overlay.verified_state(listener,"launch-local",None),
                              "nothing pending is not a rejection")
            with subprocess.Popen([sys.executable,"-c","import time; time.sleep(3)"]) as wrong_owner:
                with subprocess.Popen(command,env=env("launch-local")) as outsider:
                    await_pending()
                    self.assertFalse(overlay.verified_state(listener,"launch-local",wrong_owner))
                    self.assertEqual(outsider.wait(timeout=4),overlay.RETRY,"same UID isn't target custody")
                wrong_owner.kill()

            with subprocess.Popen([sys.executable,"-c",launcher,*command],env=env("other-token")) as wrong:
                await_pending()
                self.assertFalse(overlay.verified_state(listener,"launch-local",wrong))
                self.assertEqual(wrong.wait(timeout=4),overlay.RETRY)

            for values, expected in ((("0","0","0"),(False,0,0)), (("1","75","F"),(True,75,"F")),
                                     (("1","100","100"),(True,100,100)),
                                     (("1","75","100","m=camera:0,event-loop:9"),(True,75,100,[{"id":"camera","elapsedMs":0},{"id":"event-loop","elapsedMs":9}]))):
                command=[sys.executable,str(HELPER),"--state",*values]
                # Snapshots are idempotent: the same one is acknowledged again.
                for _ in range(2):
                    with subprocess.Popen([sys.executable,"-c",launcher,*command],env=env("launch-local")) as actual:
                        await_pending()
                        self.assertEqual(overlay.verified_state(listener,"launch-local",actual),expected)
                        self.assertEqual(actual.wait(timeout=4),overlay.SENT)

    def test_helper_exit_codes_tell_the_witness_when_to_stop(self):
        with tempfile.TemporaryDirectory() as tmp:
            base={overlay.TOKEN:"t","PATH":"/usr/bin:/bin"}
            def run(*values, endpoint):
                return subprocess.run([sys.executable,str(HELPER),"--state",*values],
                                      env={**base,overlay.ENDPOINT:endpoint},timeout=10).returncode
            self.assertEqual(run("1","50","50",endpoint=tmp+"/gone"),overlay.GONE,"closed overlay")
            self.assertEqual(run("1","101","50",endpoint=tmp+"/gone"),2,"malformed snapshot")
            with socket.socket(socket.AF_UNIX,socket.SOCK_SEQPACKET) as busy:
                # A frozen overlay never answers: retry later, don't give up.
                busy.bind(tmp+"/busy"); busy.listen(4)
                self.assertEqual(run("1","50","50",endpoint=tmp+"/busy"),overlay.RETRY)

    def test_snapshot_grammar(self):
        self.assertEqual(overlay.parse_state("STATE 1 100 F"),(True,100,"F"))
        self.assertEqual(overlay.parse_state("STATE 1 100 F m=camera:0,event-loop:10"),
                         (True,100,"F",[{"id":"camera","elapsedMs":0},{"id":"event-loop","elapsedMs":10}]))
        for bad in ("STATE 2 0 0","STATE 1 101 0","STATE 1 05 0","STATE 1 -1 0","STATE 1 50","STATE 1 50 50 x", "STATE 1 50 50 m=private-title:0", "STATE 1 50 50 m=camera:1",
                    "STATE 1 50 50 m=camera:0,camera:1", "STATE 1 50 50 m=camera:0,event-loop:600001",
                    "STATE 1 50 50 m=camera:0,event-loop:11,top-frame:10"):
            self.assertIsNone(overlay.parse_state(bad),bad)

    def test_input_reaches_controls_only_without_keyboard_focus(self):
        source = HELPER.read_text()
        self.assertIn("area.add_events(Gdk.EventMask.BUTTON_PRESS_MASK | Gdk.EventMask.BUTTON_RELEASE_MASK)", source)
        self.assertIn("Layer.set_keyboard_mode(win,Layer.KeyboardMode.NONE)", source)
        self.assertIn("cairo.RectangleInt(*DISCLOSE), cairo.RectangleInt(*CLOSE)", source)
        self.assertIn("cairo.RectangleInt(*POCKET)", source)

    def test_no_automatic_dismissal(self):
        source = HELPER.read_text()
        for gone in ("COMPLETE_VISIBLE_MS", "--timeout", "readiness timed out"):
            self.assertNotIn(gone, source)


class StartupReportStates(unittest.TestCase):
    def loaded(self):
        report = overlay.StartupReport(0)
        report.spawned(S // 10)
        report.snapshot(True, 0, 0, S)
        return report

    def test_bar_follows_measured_rails_to_one_hundred(self):
        report = overlay.StartupReport(0)
        self.assertEqual((report.main_percent(), report.label()), (0, "Starting Quickshell"))
        report.spawned(S // 10)
        self.assertEqual(report.main_percent(), 10)
        report.snapshot(False, 50, 50, S // 2)
        self.assertEqual(report.main_percent(), 10, "no rail credit before configuration")
        report.snapshot(True, 50, 25, S)
        self.assertEqual(report.main_percent(), 40 + 15 + 7)
        self.assertEqual([r[2] for r in report.rows(2 * S)], ["100%", "100%", "50%", "25%"])
        self.assertEqual([r[4] for r in report.rows(2 * S)], [1, 1, .5, .25])
        report.snapshot(True, 100, 75, 2 * S)
        self.assertEqual(report.label(), "Top Bar ready // Loading Bottom Dock")
        self.assertLess(report.main_percent(), 100)
        report.snapshot(True, 100, 100, 3 * S)
        self.assertTrue(report.ready)
        self.assertEqual((report.main_percent(), report.label(), report.panel_count()),
                         (100, "Top Bar + Bottom Dock ready", 2))
        # Timers stop at verification instead of counting the whole session.
        self.assertEqual(report.elapsed(5000 * S), 3)
        self.assertEqual([r[3] for r in report.rows(5000 * S)], [.1, .9, 1, 2])

    def test_monotonic_observations_never_buy_progress_or_rewrite_history(self):
        report = self.loaded()
        rows=[{"id":"camera","elapsedMs":0},{"id":"event-loop","elapsedMs":100}]
        report.snapshot(True,0,0,2*S,observations=rows)
        self.assertEqual(report.main_percent(),40)
        report.snapshot(True,0,0,3*S,observations=[{"id":"hospital","elapsedMs":0}])
        self.assertEqual(report.milestones,rows)
        report.snapshot(True,100,75,4*S,observations=rows+[{"id":"top-frame","elapsedMs":1500}])
        self.assertEqual(report.main_percent(),92)
        report.snapshot(True,100,100,5*S,observations=rows+[{"id":"top-frame","elapsedMs":1500},{"id":"dock-frame","elapsedMs":3100}])
        self.assertEqual(report.main_percent(),100)
        self.assertEqual(len(report.milestones),4)
        report.snapshot(True,100,100,6*S,observations=rows)
        self.assertEqual(len(report.milestones),4)

    def test_one_failed_rail_marks_that_rail_and_the_whole_load(self):
        report = self.loaded()
        report.snapshot(True, 50, "F", 2 * S)
        self.assertTrue(report.is_failed)
        self.assertEqual(report.label(), "Bottom Dock failed to load")
        self.assertIsNone(report.ended, "the healthy rail keeps loading")
        report.snapshot(True, 100, 0, 3 * S)
        rows = list(report.rows(9 * S))
        self.assertEqual([(r[2], r[5]) for r in rows[2:]], [("100%", False), ("FAILED", True)])
        self.assertEqual(report.ended, 3 * S)
        self.assertFalse(report.ready)
        self.assertLess(report.main_percent(), 100)

    def test_quickshell_exit_fails_main_and_unfinished_rows(self):
        report = self.loaded()
        report.snapshot(True, 100, 50, 2 * S)
        report.stop("Quickshell exited (255) // load failed", 3 * S)
        self.assertTrue(report.is_failed)
        self.assertEqual(report.label(), "Quickshell exited (255) // load failed")
        self.assertEqual([(r[2], r[5]) for r in report.rows(9 * S)],
                         [("100%", False), ("100%", False), ("100%", False), ("FAILED", True)])
        early = overlay.StartupReport(0)
        early.spawned(S)
        early.stop("Quickshell exited (255) // load failed", 2 * S)
        self.assertEqual([(r[2], r[5]) for r in early.rows(9 * S)],
                         [("100%", False), ("FAILED", True), ("NOT STARTED", False), ("NOT STARTED", False)])

    def test_exit_after_ready_is_not_a_load_failure(self):
        report = self.loaded()
        report.snapshot(True, 100, 100, 2 * S)
        report.stop("Quickshell exited (0) // load failed", 3 * S)
        self.assertFalse(report.is_failed)

    def test_previous_instance_that_never_exits(self):
        report = overlay.StartupReport(0)
        report.waiting = "Waiting for the previous Quickshell to exit"
        self.assertEqual(report.label(), report.waiting)
        report.stop("Quickshell already running // not started", 15 * S)
        self.assertTrue(report.is_failed)
        self.assertEqual(next(report.rows(99 * S))[2:4], ("FAILED", 15))

    def test_milestone_vocabulary_matches_actual_owner_callbacks(self):
        import json,re
        from startup_milestones import EAGER,LABELS
        source=(ROOT/"components/WidgetStartupCoordinator.qml").read_text()
        qml_ids=re.search(r"milestoneIds: (\[[\s\S]*?\])",source).group(1)
        self.assertEqual(set(json.loads(qml_ids)),set(LABELS))
        js=(ROOT/"services/notifications/StartupNotificationPolicy.js").read_text()
        labels=json.loads(re.search(r"const milestoneLabels = (\{.*?\});",js).group(1))
        self.assertEqual(labels,LABELS)
        shell=(ROOT/"shell.qml").read_text()
        callbacks=re.findall(r'Component.onCompleted: startupCoordinator.record\("([a-z-]+)"\)',shell)
        self.assertEqual(set(callbacks),set(EAGER))
        self.assertEqual(len(callbacks),len(EAGER))

    def test_ordinary_shell_does_not_load_witness(self):
        shell=(ROOT/"shell.qml").read_text()
        self.assertIn('active: !!Quickshell.env("POST_APOLLO_STARTUP_TOKEN")',shell)
        self.assertIn('source: active ? Qt.resolvedUrl("components/StartupReadinessWitness.qml") : ""',shell)

    def test_witness_reports_rails_and_retries(self):
        qs_witness=(ROOT/"components/StartupReadinessWitness.qml").read_text()
        self.assertEqual(qs_witness.count("function onFrameSwapped()"),2)
        self.assertIn('"--state"', qs_witness)
        self.assertIn("item.status === Loader.Error", qs_witness)
        self.assertIn("exitCode === 1", qs_witness)
        self.assertIn("witness.retryAt", qs_witness)


class StartupAppearance(unittest.TestCase):
    def test_appearance_matches_toast_source(self):
        appearance = load_appearance()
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

    def test_close_glyph_comes_from_cross_close_button(self):
        appearance = load_appearance()
        self.assertEqual(appearance.cross_glyph(ROOT), "\u0F12\uFE0E")
        with tempfile.TemporaryDirectory() as tmp:
            (Path(tmp)/"components").mkdir()
            (Path(tmp)/"components/CrossCloseButton.qml").write_text('    label: "\\u00D7"\n')
            self.assertEqual(appearance.cross_glyph(tmp), "\u00D7", "one-line rollback reaches here")
            self.assertEqual(appearance.cross_glyph(tmp+"/missing"), appearance.CROSS)
        cross = (ROOT/"components/CrossCloseButton.qml").read_text()
        self.assertIn("labelPixelSize: Math.round(width * 20 / 34)", cross)

    def test_fail_state_uses_progress_face_red(self):
        appearance = load_appearance()
        face = (ROOT/"components/EnergyProgressFace.qml").read_text()
        self.assertIn('property color chassisColor: phase === "failure" ? Colors.red : energyColor', face)
        self.assertIn('root.phase==="failure" && root.variant!=="ki-blast" ? Colors.red', face)
        self.assertIn('ink, dark = colors["red" if failed else "omnitrix"], colors["dark"]',
                      (ROOT/"scripts/startup_overlay_visual.py").read_text())

    def test_render_every_state_offscreen(self):
        try:
            import cairo
        except ImportError:
            self.skipTest("pycairo unavailable")
        appearance = load_appearance()
        colors = appearance.palette(ROOT)
        rows = (("Top Bar", "b", "FAILED", 1.0, .5, True),)
        for failed in (False, True):
            for diagnostics in (None, rows):
                surface = cairo.ImageSurface(cairo.FORMAT_ARGB32, *appearance.EXPANDED)
                cr = cairo.Context(surface)
                appearance.render(cr, cairo, colors, 1.0, "label", 40, 1, diagnostics,
                                  failed=failed, close_pressed=failed,
                                  milestone_summary="CALLBACKS 26/26 // Music Creation Station +20.00s")
                surface.flush()
                # Main bar ink at the fill's vertical center.
                stride, data = surface.get_stride(), surface.get_data()
                x, y = 12 + 15 + 40, 93 + 11
                b, g, r = data[y*stride + 4*x: y*stride + 4*x + 3]
                self.assertEqual(r > g, failed, f"failed={failed} main bar pixel {(r, g, b)}")


if __name__=="__main__":
    unittest.main()
