"""Source contract for the opt-in native test configuration, not a Wayland test."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
deck = (ROOT / "widgets/MediaDeckW.qml").read_text()
native = (ROOT / "widgets/MediaDeckPxNativeDetachWindow.qml").read_text()
lab = (ROOT / "px-detach-lab.qml").read_text()
shell = (ROOT / "shell.qml").read_text()


class NativeDetachLabContract(unittest.TestCase):
    def test_normal_shell_cannot_detach(self):
        self.assertIn("property bool pxNativeDetachLab: false", deck)
        self.assertNotIn("pxNativeDetachLab: true", shell)
        self.assertIn("pxNativeDetachLab: true", lab)
        self.assertEqual(deck.count("Qt.LeftButton | (deck.pxNativeDetachLab ? Qt.RightButton : Qt.NoButton)"), 2)
        self.assertIn("else deck.toggleSideMixer();", deck)
        self.assertIn("else deck.toggleRightSidePanel();", deck)

    def test_native_windows_receive_same_owned_faces(self):
        for number, face, dock in ((6, "mixerFacePanel", "mixerFaceDock"),
                                   (7, "recorderFace", "recorderFaceDock")):
            self.assertEqual(deck.count(f"id: {face}\n"), 1)
            self.assertIn(f"? px{number}NativeHost.item.faceHost : {dock}", deck)
            self.assertIn(f"onDockRequested: deck.px{number}LabDetached = false", deck)
        self.assertIn("FloatingWindow {", native)
        self.assertIn("detached.startSystemMove()", native)
        self.assertNotIn("drag.target:", native)
        self.assertNotIn("swaymsg", native)

    def test_existing_audio_owners_not_forked_in_lab(self):
        self.assertEqual(lab.count("MediaDeckW {"), 1)
        for name in ("Pipewire", "wpctl", "pw-link", "swaymsg"):
            self.assertNotIn(name, native + lab)


if __name__ == "__main__":
    unittest.main()
