import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


class HardwarePresentationContract(unittest.TestCase):
    def test_single_authority(self):
        service = (ROOT / "services/input/HardwareInventory.qml").read_text()
        registry = (ROOT / "services/input/qmldir").read_text()
        pane = (ROOT / "widgets/cpuplus/CpuPlusHardwareInventoryPane.qml").read_text()
        self.assertEqual(registry.count("singleton HardwareInventory 1.0 HardwareInventory.qml"), 1)
        self.assertEqual(service.count("scan.exec("), 1)
        self.assertIn('"-B", "-I"', service)
        self.assertNotIn("Process {", pane)
        self.assertNotIn("Timer {", service)
        self.assertIn("HardwareInventory.matching(category)", pane)
        self.assertIn("HardwareInventory.select(modelData.id)", pane)
        self.assertIn("Audio routing and controls are not connected.", pane)
        for area in ("overview", "subjects", "details"):
            self.assertIn('pane.area === "' + area + '"', pane)


if __name__ == "__main__":
    unittest.main()
