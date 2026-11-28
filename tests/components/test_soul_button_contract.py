import pathlib
import unittest
import xml.etree.ElementTree as ET

ROOT = pathlib.Path(__file__).resolve().parents[2]

class SoulButtonContract(unittest.TestCase):
    def test_shared_wrappers_and_registration(self):
        self.assertIn("SoulButton 1.0 SoulButton.qml", (ROOT / "components/qmldir").read_text())
        for p in ("components/InformationButton.qml", "widgets/appcontrol/ProcessInformationButton.qml"):
            s = (ROOT / p).read_text()
            self.assertIn("SoulButton {", s)
            self.assertNotIn("MouseArea", s)

    def test_native_input_and_glow(self):
        s = (ROOT / "components/SoulButton.qml").read_text()
        for fragment in ('ActionButton {', 'accentColor: Colors.yellow', 'showLabel: false',
                         'acceptedButtons: Qt.LeftButton', 'keyboardActivationSignal: "leftClicked"',
                         'contentGlowSource: soulArtwork'):
            self.assertIn(fragment, s)
        for plane in ("Content", "Soft"):
            for state in ("idle", "hover", "pressed", "selected", "keyboardSelected"):
                self.assertIn(f"{state}{plane}GlowColor: Colors.magenta", s)
        self.assertNotIn("MouseArea", s)
        self.assertNotIn("Timer {", s)

    def test_vector_artwork(self):
        ns = {"s": "http://www.w3.org/2000/svg"}
        geometries = []
        for suffix in ("", "-active"):
            root = ET.parse(ROOT / f"assets/prism/soul-joy-compact{suffix}.svg").getroot()
            paths = root.findall(".//s:path", ns)
            self.assertEqual(len(paths), 3)
            geometries.append([p.attrib["d"] for p in paths])
            for tag in ("rect", "filter", "image", "radialGradient", "circle"):
                self.assertFalse(root.findall(f".//s:{tag}", ns))
            self.assertEqual(root.find("s:g", ns).attrib["fill"], "none")
        self.assertEqual(*geometries)
        self.assertTrue((ROOT / "assets/prism/soul-joy.svg").is_file())
        s = (ROOT / "components/SoulButton.qml").read_text()
        self.assertIn("soul-joy-compact.svg", s)
        self.assertIn("soul-joy-compact-active.svg", s)
        self.assertIn("contentGlowRadius: 4", s)
        self.assertIn("contentGlowSamples: 5", s)


if __name__ == "__main__":
    unittest.main()
