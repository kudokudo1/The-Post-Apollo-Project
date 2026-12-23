from pathlib import Path
import re
import unittest
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[2]

class LocalSearchArt(unittest.TestCase):
    def test_art_preserves_lit_and_unlit_scope(self):
        text = (ROOT / "widgets/MediaDeckBrowserControls.qml").read_text()
        self.assertIn('readonly property bool localSearchScope: discovery ? discovery.directory === true', text)
        self.assertIn('["local-mpd", "library-favorites"].includes(deckHost.catalogSource)', text)
        self.assertIn('onClicked: { if (bay.discovery) bay.discovery.search(); else bay.deckHost.searchLibrary(); }', text)
        self.assertIn('if (submit) bay.deckHost.searchLibrary();', text)
        for name in ("local-search-microscope", "local-search-microscope-inset", "hifi-local-search-lens-edge"):
            self.assertIn(name + ".svg", text)
            svg = ET.parse(ROOT / "assets/icons" / (name + ".svg")).getroot()
            self.assertEqual(svg.attrib["viewBox"], "0 0 32 32")
        self.assertIn("remote-search-telescope.svg", text)
        self.assertIn("remote-search-telescope-inset.svg", text)
        self.assertIn("hifi-search-lens-edge.svg", text)
    def test_discovery_local_filter_not_network_provider(self):
        text = (ROOT / "widgets/MediaDeckDiscoveryPane.qml").read_text()
        self.assertIn("readonly property bool directory: !provider", text)
        self.assertIn("filter = term.toLowerCase()", text)
        self.assertIn("Qt.openUrlExternally(provider.searchUrl", text)
        self.assertIn('helper, "search", term', text)

if __name__ == "__main__":
    unittest.main()
