"""Source contracts for passive III.3 panel; not a native rendering test."""
import importlib.util
import json
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
WIDGETS = ROOT / "widgets/cpuplus"
PANE = (WIDGETS / "CpuPlusSettingsAiConnectionsPane.qml").read_text()
SELECTOR = (WIDGETS / "CpuPlusSettingsConnectionsListPane.qml").read_text()
DETAILS = (WIDGETS / "CpuPlusSettingsConnectionsDetailsPane.qml").read_text()
HOST = (ROOT / "widgets/CpuPlusW.qml").read_text()
SPEC = importlib.util.spec_from_file_location(
    "catalog", ROOT / "services/connections/ai_capability_catalog.py")
CATALOG = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(CATALOG)


class PassivePanel(unittest.TestCase):
    def test_catalog_parity(self):
        match = re.search(r"readonly property var capabilityRows: (\[[^\n]+\])", PANE)
        self.assertIsNotNone(match)
        rows = CATALOG.catalog()
        self.assertEqual(json.loads(match.group(1)), [row["capability"] for row in rows])
        self.assertEqual(len(rows), 6)
        self.assertTrue(all(row["enabled"] is False and row["state"] == "HOLD" for row in rows))
        self.assertIn('text: "DEFINED // " + aiPane.capabilityRows.length + "   ENABLED // 0"', PANE)

    def test_selection_and_existing_routes(self):
        self.assertIn('selector.providerSelected("ai-connections")', SELECTOR)
        self.assertIn('selector.selectedId === "ai-connections"', SELECTOR)
        self.assertIn("model: ConnectionsRegistry.rows", SELECTOR)
        self.assertIn("selector.providerSelected(modelData.id)", SELECTOR)
        self.assertIn('readonly property bool aiSelected: selectedId === "ai-connections"', DETAILS)
        self.assertIn("CpuPlusSettingsAiConnectionsPane {", DETAILS)
        self.assertIn("visible: details.aiSelected", DETAILS)
        self.assertIn("visible: !details.aiSelected", DETAILS)
        self.assertIn("enabled: !details.aiSelected", DETAILS)
        self.assertIn("onProviderSelected: function(providerId)", HOST)
        self.assertIn("cpuPlusWindow.selectedConnectionId = providerId;", HOST)
        self.assertIn("selectedId: cpuPlusWindow.selectedConnectionId", HOST)

    def test_passive_and_truthful(self):
        for label in ("PHASE II // PILOT VERIFIED", "LIVE ENROLLMENT // UNVERIFIED",
                      "CATALOG PREVIEW // NO LIVE ASSISTANT STATUS OR GRANTS",
                      "GRANT / CONNECT // UNAVAILABLE", "PRODUCTION ACCESS // HOLD"):
            self.assertIn(label, PANE)
        for forbidden in ("ActionButton", "MouseArea", "TapHandler", "Process {",
                          "Timer {", "FileView", "ConnectionsBroker", "ConnectionsRegistry",
                          "Quickshell", "XmlHttpRequest", "XMLHttpRequest", "onClicked",
                          "Component.onCompleted", "onVisibleChanged"):
            self.assertNotIn(forbidden, PANE)
        self.assertEqual(re.findall(r'(?m)^import (.+)$', PANE),
                         ["QtQuick", '"../../components"'])


if __name__ == "__main__":
    unittest.main(verbosity=2)
