import json
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]

class TomographCatalog(unittest.TestCase):
    def test_source_records(self):
        source = (ROOT / "services/tomograph/ServiceCatalog.js").read_text()
        rows = json.loads(re.search(r"return (\[.*?\]);", source, re.S).group(1))
        self.assertEqual(len(rows), 102)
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

    def test_app_support_is_observation_only(self):
        source = (ROOT / "services/tomograph/ServiceCatalog.js").read_text()
        rows = json.loads(re.search(r"return (\[.*?\]);", source, re.S).group(1))
        row = next(r for r in rows if r["id"] == "app-support-health-producer")
        self.assertEqual(row["source"], "services/notifications/AppSupportHealthNotificationProducer.qml")
        self.assertEqual(row["kind"], "Event-driven read-only evidence")
        self.assertIn("no application-health verdict", row["detail"])
        self.assertIn('"app-support-health-producer":"APP_SUPPORT_HEALTH"', source)

    def test_knowledge_activity_only(self):
        source = (ROOT / "services/tomograph/ServiceCatalog.js").read_text()
        rows = json.loads(re.search(r"return (\[.*?\]);", source, re.S).group(1))
        row = next(r for r in rows if r["id"] == "knowledge-execution")
        self.assertEqual(row["source"], "services/knowledge/KnowledgeExecution.qml")
        self.assertIn("Owner-reported activity", row["detail"])
        self.assertIn('"knowledge-execution":"KNOWLEDGE"', source.split("function evidenceLinks", 1)[1])

    def test_view_is_read_only(self):
        source = (ROOT / "widgets/TomographW.qml").read_text()
        overview = (ROOT / "widgets/TomographSubjectOverview.qml").read_text()
        inventory = (ROOT / "widgets/TomographSourceInventory.qml").read_text()
        self.assertIn("A curated list of monitored subjects", overview)
        self.assertIn("These are source files, not running services", inventory)
        self.assertIn("Catalog.find(selectedServiceId)", source)
        self.assertIn("Catalog.relationshipText(root.subject)", overview)
        self.assertIn("sourceComponent: TomographSubjectOverview", source)
        self.assertIn("Observation.describe(modelData.id, root.voiceState, root.voiceBusy,", source)
        self.assertIn("INSTANCE / ACTIVITY / HEALTH // UNKNOWN",
                      (ROOT / "services/tomograph/RuntimeObservation.js").read_text())
        self.assertIn("root.menuOpen ? root.subjectRows : []", source)
        for forbidden in ("Process {", "Timer {", "Quickshell.Io", "HyperVoiceService {"):
            self.assertNotIn(forbidden, source)

if __name__ == "__main__":
    unittest.main()
