import json
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]

class TomographCatalog(unittest.TestCase):
    def test_source_records(self):
        source = (ROOT / "services/tomograph/ServiceCatalog.js").read_text()
        rows = json.loads(re.search(r"return (\[.*?\]);", source, re.S).group(1))
        self.assertEqual(len(rows), 15)
        self.assertEqual(len({row["id"] for row in rows}), len(rows))
        for row in rows:
            self.assertTrue((ROOT / row["source"]).is_file())
            self.assertTrue(row["owner"])
            self.assertNotIn("state", row)
            for link in row["relationships"]:
                self.assertIn(link["marker"], (ROOT / link["source"]).read_text())
            if row["kind"] == "Shared singleton":
                path = ROOT / row["source"]
                self.assertIn("pragma Singleton", path.read_text())
                self.assertIn("singleton " + path.stem + " 1.0 " + path.name,
                              (path.parent / "qmldir").read_text())
        self.assertNotIn("Process {", source)
        self.assertNotIn("Timer {", source)

    def test_view_is_read_only(self):
        source = (ROOT / "widgets/TomographW.qml").read_text()
        self.assertIn("PARTIAL INVENTORY", source)
        self.assertIn("Catalog.filter(catalogRows, selectedDomain)", source)
        self.assertIn("Catalog.relationshipText(modelData)", source)
        self.assertIn("Observation.describe(modelData.id, root.voiceState, root.voiceBusy,", source)
        self.assertIn("INSTANCE / ACTIVITY / HEALTH // UNKNOWN",
                      (ROOT / "services/tomograph/RuntimeObservation.js").read_text())
        self.assertIn("root.menuOpen && !root.historyView && !root.resourcesView ? root.filteredRows : []", source)
        for forbidden in ("Process {", "Timer {", "Quickshell.Io", "HyperVoiceService {"):
            self.assertNotIn(forbidden, source)

if __name__ == "__main__":
    unittest.main()
