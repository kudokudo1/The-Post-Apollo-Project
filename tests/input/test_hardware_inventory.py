import importlib.util
from pathlib import Path
import tempfile
import struct
import unittest

spec = importlib.util.spec_from_file_location("inventory", Path(__file__).resolve().parents[2] / "services/input/HardwareInventory.py")
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)


class InventoryTest(unittest.TestCase):
    def test_grouping_and_distinct_identical_devices(self):
        with tempfile.TemporaryDirectory() as tmp:
            base = Path(tmp)
            root, udev = base / "class", base / "udev"
            root.mkdir()
            udev.mkdir()
            def endpoint(port, interface, n, name, caps):
                usb = base / "devices" / port
                usb.mkdir(parents=True, exist_ok=True)
                for key, value in {"idVendor": "25a7", "idProduct": "fa07", "product": "Receiver"}.items():
                    (usb / key).write_text(value)
                iface = usb / interface
                iface.mkdir(exist_ok=True)
                (iface / "bInterfaceNumber").write_text(interface)
                node = iface / "input" / ("input" + str(n))
                ev = node / ("event" + str(n))
                ev.mkdir(parents=True)
                (node / "name").write_text(name)
                (ev / "dev").write_text("13:" + str(n))
                (root / ev.name).symlink_to(ev)
                (udev / ("c13:" + str(n))).write_text("".join("E:ID_INPUT_" + c + "=1\n" for c in caps))
            endpoint("usb1", "00", 16, "Receiver", ["MOUSE"])
            endpoint("usb1", "01", 17, "Receiver Keyboard", ["KEYBOARD"])
            endpoint("usb2", "00", 20, "Receiver", ["MOUSE"])
            endpoint("usb3", "03", 21, "Microphone Consumer Control", [])
            endpoint("usb4", "00", 22, "Drawing Tab", ["TABLET"])
            endpoint("usb4", "01", 23, "Drawing Tab Pad", ["TABLET_PAD"])
            result = mod.inventory(root, udev)
            self.assertEqual(result["status"], "ok")
            self.assertEqual(len(result["groups"]), 4)
            groups = {Path(g["id"]).name: g for g in result["groups"]}
            self.assertEqual(len(groups["usb1"]["endpoints"]), 2)
            self.assertEqual(len(groups["usb2"]["endpoints"]), 1)
            self.assertIn("pointer-capable", groups["usb1"]["categories"])
            self.assertIn("keyboard-capable", groups["usb1"]["categories"])
            self.assertIn("audio-candidate", groups["usb3"]["categories"])
            self.assertIn("tablet-capable", groups["usb4"]["categories"])
            self.assertEqual(len(groups["usb4"]["endpoints"]),2)
            self.assertNotIn("pointer-capable", groups["usb3"]["categories"])
            self.assertEqual(groups["usb1"]["endpoints"][0]["interface"], "00")
            (root / "event99").symlink_to(base / "missing")
            result = mod.inventory(root, udev)
            self.assertEqual(result["status"], "partial")
            self.assertEqual(len(result["groups"]), 4)

    def test_tablet_capability_metadata_is_independent_from_event_stream(self):
        def bitmap(codes):
            bits = struct.calcsize("L") * 8
            mask = sum(1 << n for n in codes)
            return " ".join(format((mask >> i) & ((1 << bits)-1), "x")
                            for i in reversed(range(0, max(1, mask.bit_length()), bits)))
        # Three different pen switches, six pad buttons, a reported axis.
        pen = {"capabilities":["tablet"],"kernel_capabilities":{"key":bitmap([0x14b,0x14c,0x149,30]),"abs":"0","rel":"0"}}
        pad = {"capabilities":["tablet_pad"],"kernel_capabilities":{"key":bitmap([0x100,0x101,0x102,0x103,0x104,0x2c0,30]),"abs":bitmap([0x08]),"rel":bitmap([0x06])}}
        self.assertEqual({c["label"] for c in mod.tablet_controls(pen)}, {"BTN_STYLUS","BTN_STYLUS2","BTN_STYLUS3"})
        controls=mod.tablet_controls(pad)
        self.assertEqual(sum(c["kind"]=="pad-button" for c in controls),6)
        self.assertEqual({c["label"] for c in controls if c["kind"]=="pad-axis"},{"ABS_WHEEL","REL_HWHEEL"})
        self.assertEqual(mod.tablet_controls(dict(pad,capabilities=["keyboard"])),[])
        self.assertFalse(any(c["code"]==30 for c in controls))

    def test_missing_udev_keeps_endpoint(self):
        with tempfile.TemporaryDirectory() as tmp:
            base = Path(tmp)
            root = base / "class"
            root.mkdir()
            node = base / "devices" / "virtual" / "input0"
            ev = node / "event0"
            ev.mkdir(parents=True)
            (node / "name").write_text("Virtual")
            (ev / "dev").write_text("13:0")
            (root / "event0").symlink_to(ev)
            result = mod.inventory(root, base / "absent")
            group = result["groups"][0]
            self.assertEqual(group["categories"], ["virtual"])
            self.assertFalse(group["endpoints"][0]["udev_available"])

if __name__ == "__main__":
    unittest.main()
