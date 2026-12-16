import pathlib
import unittest
import xml.etree.ElementTree as ET

ROOT = pathlib.Path(__file__).resolve().parents[2]

class TomographFoundation(unittest.TestCase):
    def test_artwork_and_registration(self):
        art = ET.parse(ROOT / "assets/tomograph/tomograph.svg").getroot()
        self.assertEqual(art.attrib["viewBox"], "14 10 72 113")
        rings = art.findall(".//{http://www.w3.org/2000/svg}circle")
        self.assertEqual([r.attrib["stroke"] for r in rings], ["#00D7EB", "#00D7EB"])
        self.assertIn("TomographButton 1.0 TomographButton.qml", (ROOT / "components/qmldir").read_text())

    def test_dock_order_and_toggle(self):
        shell = (ROOT / "shell.qml").read_text()
        bottom = shell.split("// ===== BOTTOM-CENTER SYSTEM TRAY", 1)[1].split("// ===== BOTTOM UTILITIES", 1)[0]
        self.assertLess(bottom.index("TomographDock {"), bottom.index("ProjectorDock {"))
        self.assertIn("item: trashWindow.dockButtonItem", bottom)
        self.assertIn("onToggleRequested: tomographWindow.toggle()", shell)
        for name, margin in (("Tomograph", 73), ("Projector", 131)):
            dock = (ROOT / f"modules/{name}Dock.qml").read_text()
            mount = bottom.split(f"{name}Dock {{", 1)[1].split("\n        }", 1)[0]
            self.assertIn(f"x: {margin}", mount)
            self.assertIn("width: 50", dock)
            self.assertIn("item: " + name.lower() + "Dock.buttonItem", bottom)

    def test_no_execution_or_polling(self):
        for path in ("modules/TomographDock.qml", "widgets/TomographW.qml", "components/TomographButton.qml"):
            source = (ROOT / path).read_text()
            for forbidden in ("Process {", "Timer {", "Quickshell.execDetached", "import Quickshell.Io"):
                self.assertNotIn(forbidden, source)
        widget = (ROOT / "widgets/TomographW.qml").read_text()
        self.assertIn("Observation.describe(modelData.id, root.voiceState, root.voiceBusy,", widget)
        self.assertIn("width: root.menuOpen ? panel.width : 0", widget)

if __name__ == "__main__":
    unittest.main()
