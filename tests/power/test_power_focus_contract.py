#!/usr/bin/env python3
from pathlib import Path
import unittest
ROOT=Path(__file__).resolve().parents[2]
SOURCE=(ROOT/"modules/Power.qml").read_text()

class PowerFocus(unittest.TestCase):
    def test_no_open_bound_item_focus(self):
        self.assertNotIn("focus: menuOpen", SOURCE)
        self.assertEqual(SOURCE.count("powerMenu.forceActiveFocus()"), 1)
        self.assertIn("|| !mappedKeyboardReady || !keyboardFocusPending", SOURCE)
        self.assertIn("onFrameSwapped()", SOURCE)
        self.assertIn("epoch !== keyboardFocusEpoch || frameWindow !== mappedPowerWindow", SOURCE)
        self.assertIn("Qt.callLater(() => powerWindow.acquireMappedKeyboard(epoch, frameWindow))", SOURCE)
        self.assertIn("backingWindowVisible && !!mappedPowerWindow", SOURCE)
    def test_click_and_keyboard_have_different_intent(self):
        self.assertIn("powerWindow.toggleMenu(false)", SOURCE)
        self.assertIn("powerWindow.toggleMenu(true)", SOURCE)
        self.assertIn("keyboardRequested = withKeyboard", SOURCE)
        self.assertIn("WlrLayershell.keyboardFocus: mappedKeyboardReady", SOURCE)
        self.assertIn("keyboardFocusBoost ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand", SOURCE)
        self.assertIn("interval: 180", SOURCE)
        self.assertIn("onTriggered: powerWindow.keyboardFocusBoost = false", SOURCE)
        self.assertIn("keyboardFocusRelease.stop()", SOURCE)
    def test_dock_art_owned_outside_transient_window_data(self):
        self.assertIn("property Item hostedDockArea: Item {", SOURCE)
        self.assertIn("parent: powerWindow.dockHost ?? powerWindow.contentItem", SOURCE)
    def test_power_shadows_have_stable_sibling_sources(self):
        self.assertNotRegex(SOURCE, r"(?m)^\s*DropShadow \{")
        self.assertNotIn("layer.enabled:", SOURCE)
        self.assertNotIn("layer.effect:", SOURCE)
        self.assertIn("component PowerSurfaceGlow: Item", SOURCE)
        self.assertIn("safeSource: shapeInk", SOURCE)
        self.assertIn("component PowerGlyphGlow: TextHashGlow", SOURCE)
        self.assertEqual(SOURCE.count("PowerSurfaceGlow {"), 9)
        self.assertEqual(SOURCE.count("PowerGlyphGlow {"), 8)
        self.assertNotIn("source: powerMenu", SOURCE)
        self.assertIn("opacity: illuminated ? 1.0 : 0", SOURCE)
        self.assertRegex(SOURCE, r"Qt\.callLater\(\(\) => \{\s*powerWindow\.toggleMenu\(false\);")
    def test_exit_owner_runs_only_after_checkpoint_gate(self):
        for action in ("logout","reboot","shutdown"):
            self.assertEqual(SOURCE.count(action+"Process.running=true"),1)
            self.assertIn('powerWindow.requestConfirmedExit("'+action+'")',SOURCE)
        self.assertIn("onExitRequested: action=>powerWindow.performConfirmedExit(action)",SOURCE)
        self.assertIn("onExited:(code,status)=>exitGate.complete(code,status===0)",SOURCE)
        self.assertIn("onLeftClicked:exitGate.continueWithoutSave()",SOURCE)
        self.assertIn("onLeftClicked:exitGate.cancel()",SOURCE)
    def test_destructive_confirmation_guard_preserved(self):
        guard=SOURCE.split("if (confirmShutdown || confirmReboot) {",1)[1].split("if (!menuOpen)",1)[0]
        self.assertIn("event.key === Qt.Key_Escape",guard)
        self.assertIn("event.accepted = true;",guard)
        self.assertIn("return;",guard)
        self.assertNotIn("Process.running",guard)

if __name__=="__main__":
    unittest.main()
