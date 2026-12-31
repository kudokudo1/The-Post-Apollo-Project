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
                         'contentGlowSource: null', 'contentGlowEnabled: false',
                         'ArtworkHashGlow {', 'safeSource: soulArtwork', 'PrismBorderGlow {'):
            self.assertIn(fragment, s)
        for plane in ("Content", "Soft"):
            for state in ("idle", "hover", "pressed", "selected", "keyboardSelected"):
                self.assertIn(f"{state}{plane}GlowColor: Colors.magenta", s)
        self.assertNotIn("MouseArea", s)
        self.assertNotIn("Timer {", s)

    def test_shared_information_state(self):
        s = (ROOT / "components/SoulButton.qml").read_text()
        for fragment in ("readonly property bool pinned:", "readonly property bool informationOpen:",
                         "(hovered || pinned)", "selected: informationOpen",
                         "pinState.held = !pinState.held", "onContextIdChanged: dismissInformation()",
                         "onVisibleChanged: if (!visible) dismissInformation()",
                         "onAvailableChanged: if (!available) dismissInformation()",
                         "onInteractiveChanged: if (!interactive) dismissInformation()",
                         "onInformationEnabledChanged: if (!informationEnabled) dismissInformation()"):
            self.assertIn(fragment, s)
        for file, button in (
            ("CpuPlusMemoryActuatorPane.qml", "memoryDiagnosticInfo"),
            ("CpuPlusResourceDiagnosticsPane.qml", "resourceInfoButton"),
        ):
            source = (ROOT / "widgets/cpuplus" / file).read_text()
            self.assertIn(button + ".informationOpen", source)
            self.assertNotIn(button + ".hovered", source)

    def test_vector_artwork(self):
        ns = {"s": "http://www.w3.org/2000/svg"}
        geometries = []
        for suffix in ("", "-active"):
            root = ET.parse(ROOT / f"assets/prism/soul-kudo-compact{suffix}.svg").getroot()
            paths = root.findall(".//s:path", ns)
            self.assertEqual(len(paths), 3)
            geometries.append([p.attrib["d"] for p in paths])
            for tag in ("rect", "filter", "image", "radialGradient", "circle"):
                self.assertFalse(root.findall(f".//s:{tag}", ns))
            self.assertEqual(root.find("s:g", ns).attrib["fill"], "none")
        self.assertEqual(*geometries)
        self.assertTrue((ROOT / "assets/prism/soul-kudo.svg").is_file())
        s = (ROOT / "components/SoulButton.qml").read_text()
        self.assertIn("soul-kudo-compact.svg", s)
        self.assertIn("soul-kudo-compact-active.svg", s)
        self.assertIn('soulName: "Kudo//Kudo2"', s)
        self.assertIn('creatorHandle: "kudokudo1"', s)
        # Inherit the shared ActionButton calibration, rather than copying it.
        for prop in ("Radius", "Samples", "IdleOpacity", "HoverOpacity",
                     "PressedOpacity", "SelectedOpacity", "KeyboardSelectedOpacity"):
            self.assertNotRegex(s, rf"(?m)^\s*contentGlow{prop}:")
        self.assertNotRegex(s, r"(?m)^\s*spread:")
        self.assertIn("ArtworkHashGlow {", s)
        self.assertIn("flameMode: true; compact: true", s)
        self.assertIn("root.effectiveContentGlowOpacity", s)
        self.assertIn("width: root.artworkExtent", s)
        self.assertIn("height: root.artworkExtent", s)
        self.assertIn("height: width", s)
        self.assertIn("sourceSize: Qt.size(192, 192)", s)
        self.assertIn("status === Image.Ready", s)
        self.assertEqual(s.count("ArtworkHashGlow {"), 1)
        self.assertNotIn("layer.effect: DropShadow {", s)
        self.assertNotIn("source: soulArtwork", s)
        self.assertNotIn("mapToItem(", s)

    def test_diagnostic_rows_scale_and_reserve_actual_width(self):
        for file, name in (
            ("CpuPlusMemoryActuatorPane.qml", "memoryDiagnosticInfo"),
            ("CpuPlusResourceDiagnosticsPane.qml", "resourceInfoButton"),
        ):
            source = (ROOT / "widgets/cpuplus" / file).read_text()
            self.assertIn(f"parent.width-{name}.width-parent.spacing", source)
            self.assertIn(f"height: {name}.height", source)
            self.assertIn("Math.min(36, Math.round(parent.width / 12))", source)


if __name__ == "__main__":
    unittest.main()
