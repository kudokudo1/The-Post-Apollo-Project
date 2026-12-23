"""Source contract for the opt-in native test configuration, not a Wayland test."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
deck = (ROOT / "widgets/MediaDeckW.qml").read_text()
native = (ROOT / "widgets/MediaDeckPxNativeDetachWindow.qml").read_text()
lab = (ROOT / "px-detach-lab.qml").read_text()
shell = (ROOT / "shell.qml").read_text()
ordinary = (ROOT / "modules/Mediaplayer.qml").read_text()


class NativeDetachLabContract(unittest.TestCase):
    def test_normal_hifi_enters_docked_and_lazy(self):
        self.assertIn("property bool pxNativeDetachAvailable: false", deck)
        self.assertEqual(ordinary.count("MediaDeckW {"), 1)
        self.assertIn("MediaDeckW {\n        pxNativeDetachAvailable: true", ordinary)
        self.assertNotIn("px-detach-lab.qml", shell)
        self.assertIn("pxNativeDetachAvailable: true", lab)
        self.assertEqual(deck.count("Qt.LeftButton | (deck.pxNativeDetachAvailable ? Qt.RightButton : Qt.NoButton)"), 3)
        for n in (6, 7):
            self.assertIn(f"property bool px{n}Detached: false", deck)
            self.assertIn(f"property bool px{n}NativeHostRequested: false", deck)
            self.assertIn(f"active: deck.pxNativeDetachAvailable && deck.px{n}NativeHostRequested", deck)
            self.assertIn(f"onStatusChanged: if (status === Loader.Error) {{\n            deck.px{n}Detached = false", deck)
        self.assertIn("else deck.toggleSideMixer();", deck)
        self.assertIn("else deck.toggleRightSidePanel();", deck)
        self.assertIn("else deck.toggleOpticalBay();", deck)
        self.assertIn("property bool opticalNativeHostRequested: false", deck)
        self.assertIn("active: deck.pxNativeDetachAvailable && deck.opticalNativeHostRequested", deck)

    def test_native_windows_receive_same_owned_faces(self):
        for number, face, dock in ((6, "mixerFacePanel", "mixerFaceDock"),
                                   (7, "recorderFace", "recorderFaceDock")):
            self.assertEqual(deck.count(f"id: {face}\n"), 1)
            self.assertIn(f"? px{number}NativeHost.item.faceHost : {dock}", deck)
            self.assertIn(f"onDockRequested: deck.px{number}Detached = false", deck)
        self.assertEqual(deck.count("id: opticalHousing\n"), 1)
        self.assertIn("? opticalNativeHost.item.faceHost : opticalBoard", deck)
        self.assertIn("onDockRequested: deck.opticalDetached = false", deck)
        self.assertEqual(deck.count("bareChassis: true"), 6)
        self.assertIn("component LowerPanelPortWindow: MediaDeckPxNativePortWindow", deck)
        self.assertEqual(deck.count("sourceComponent: LowerPanelPortWindow {"), 2)
        for module in ("PX-6", "PX-7", "Optical", "Hi-Fi Context Tray"):
            self.assertIn(f'moduleName: "{module}"\n            bareChassis: true', deck)
        self.assertIn('moduleName: deck.receiverModelName + " Receiver"\n            bareChassis: true', deck)
        self.assertIn("FloatingWindow {", native)
        self.assertIn("detached.startSystemMove()", native)
        self.assertNotIn("drag.target:", native)
        self.assertEqual(native.count("swaymsg"), 2)
        self.assertIn('initialMove.exec(["swaymsg", "[con_id=" + body.id + "]"', native)
        self.assertIn("initialPlacementPending || !visible || moveTicket", native)
        self.assertIn('compositorGeometry.exec(["swaymsg", "-r", "-t", "get_tree"])', native)
        self.assertIn("Qt.FramelessWindowHint", native)
        self.assertIn("if (!moveTicket || !lostPointer || returned) return;", native)
        self.assertIn("witnessId === body.id && matches", native)
        self.assertIn("SwayBody.matchesDock(body, moveTicket.seat, dockGuideCapture)", native)
        for gap in ("mixerRevealGap", "recorderRevealGap", "opticalRevealGap"):
            self.assertIn(f"dockGuideCapture: deck.nativeDockGuideFit(deck.{gap}", deck)
        self.assertEqual(deck.count("NativeSidecarDockReturn { nativeHost:"), 7)
        for host in ("px1", "px2", "px6", "px7", "optical", "context", "receiver"):
            self.assertEqual(deck.count(f"NativeSidecarDockReturn {{ nativeHost: {host}NativeHost.item }}"), 1)
        self.assertNotIn("NativeSidecarDockPreview", deck)
        self.assertIn("!!deck.nativeDockGuideFit(gap, bodyHeight)", deck)
        self.assertIn("PORTS STAY ON THE DECK", native)
        self.assertIn("maximumSize: minimumSize", native)

    def test_single_close_handlers_preserve_existing_reset(self):
        self.assertEqual(deck.count("onRightSidePanelOpenChanged:"), 1)
        self.assertEqual(deck.count("onSideMixerOpenChanged:"), 1)
        self.assertEqual(deck.count("onPxNativeDetachAvailableChanged:"), 1)
        self.assertNotIn("onPxNativeDetachLabChanged:", deck)
        self.assertIn("if (!rightSidePanelOpen) {\n        if (pendingNativeDockMap === \"px7\") pendingNativeDockMap = \"\";\n        px7Detached = false;\n        recorderLiveMode = false;", deck)
        self.assertIn("|| plugDragLayer.owner) return;", deck)

    def test_staged_first_map_only_transfers_after_exact_owned_witness(self):
        port = (ROOT / "widgets/MediaDeckPxNativePortWindow.qml").read_text()
        self.assertIn("mask: stagedDockMap ? stagedMask : hardwareMask", port)
        self.assertIn("viewport.x", port)
        self.assertIn("viewport.y", port)
        for module in ("tray", "px6", "px7", "optical"):
            self.assertIn(f'stagedDockMap: deck.pendingNativeDockMap === "{module}"', deck)
        self.assertIn("acceptStagedWitness(body);", native)
        self.assertIn("stagedMapTarget.id !== body.id", native)
        self.assertIn("finishStagedMap(false)", native)
        self.assertIn("body.output !== screen?.name", native)

    def test_existing_audio_owners_not_forked_in_lab(self):
        self.assertEqual(lab.count("MediaDeckW {"), 1)
        for name in ("Pipewire", "wpctl", "pw-link"):
            self.assertNotIn(name, native + lab)


if __name__ == "__main__":
    unittest.main()
