import copy
from concurrent.futures import ThreadPoolExecutor
import importlib.util
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

SCRIPT = Path(__file__).resolve().parents[2] / "scripts/media/apollosong_cord_layouts.py"
SPEC = importlib.util.spec_from_file_location("apollosong_cord_layouts", SCRIPT)
M = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(M)


def layout(*cords):
    return {"version": 1, "cords": list(cords)}


def park(head, x=21):
    return dict(head=head, x=x, y=38, angle=-85)


FACTORY = layout(dict(id="stock-library-deck-out", kind="analog", mode=None, origin="stock", output="HDMI-A-1",
                      ends=[dict(head="mediaDeckUnderbodyJack", socket="hifi:deck-out"), park("mediaDeckUnderbodyFreePlug")]))


def spawn(n, kind, target=None):
    ident = f"apollosong-gear-{n}"
    ends = (":a", ":b") if kind == "usb-c" else (":out-plug", ":loose-end")
    return dict(id=ident, kind=kind, mode="mono" if kind == "analog-mode" else None, origin="spawned", output="HDMI-A-1",
                ends=[dict(head=ident+ends[0], socket=target) if target else park(ident+ends[0]), park(ident+ends[1])])


def socket(connector="analog", *, output="HDMI-A-1", occupant="", exposed=True, allowed=None):
    return dict(connector=connector, output=output, occupant=occupant, exposed=exposed, allowedHeads=allowed)


class LayoutTest(unittest.TestCase):
    def test_named_load_does_not_write_or_change_default(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "owned" / "layouts.json"
            store = M.CordLayouts(path)
            self.assertEqual(store.startup(FACTORY), {"source": "factory", "layout": FACTORY})
            self.assertFalse(path.parent.exists())
            default = layout(spawn(1, "analog"))
            named = layout(spawn(2, "usb-c"), spawn(4, "analog-mode"))
            store.save_default(default)
            store.save_named("Bench", named)
            before = path.read_bytes()
            self.assertEqual(store.load_named("Bench"), named)
            self.assertEqual(path.read_bytes(), before)
            self.assertEqual(store.startup(FACTORY), {"source": "user-default", "layout": default})
            self.assertEqual(store.names(), ["Bench"])
            with self.assertRaises(FileExistsError):
                store.save_named("Bench", default)
            with self.assertRaises(KeyError):
                store.save_named("Untitled", default, update=True)
            store.save_named("Bench", default, update=True)
            self.assertEqual(store.load_named("Bench"), default)
            self.assertNotIn(b"factory", path.read_bytes())
            self.assertEqual(path.stat().st_mode & 0o777, 0o600)

    def test_invalid_or_failed_write_keeps_previous_snapshot(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "owned" / "layouts.json"
            store = M.CordLayouts(path)
            store.save_default(FACTORY)
            before = path.read_bytes()
            duplicate = layout(spawn(1, "analog"), spawn(1, "analog"))
            with self.assertRaises(ValueError):
                store.save_default(duplicate)
            injection = copy.deepcopy(FACTORY)
            injection["cords"][0]["route"] = {"startPlayback": True}
            with self.assertRaises(ValueError):
                store.save_default(injection)
            with patch.object(M.os, "replace", side_effect=OSError("synthetic write failure")):
                with self.assertRaises(OSError):
                    store.save_named("Bench", FACTORY)
            self.assertEqual(path.read_bytes(), before)
            self.assertEqual(sorted(p.name for p in path.parent.iterdir()), ["layouts.json", "layouts.json.lock"])

    def test_concurrent_explicit_saves_preserve_other_slot(self):
        with tempfile.TemporaryDirectory() as tmp:
            store = M.CordLayouts(Path(tmp) / "owned" / "layouts.json")
            with ThreadPoolExecutor(max_workers=4) as pool:
                writes = [pool.submit(store.save_named, f"Layout {i}", FACTORY) for i in range(8)]
                for write in writes:
                    write.result()
            self.assertEqual(store.names(), [f"Layout {i}" for i in range(8)])

    def test_typed_socket_plan_and_no_auto_choice(self):
        out = {"HDMI-A-1": (1280, 750)}
        snap = layout(spawn(8, "analog-mode","px6:wx-in"), spawn(9,"usb-c","px6:usb-c"))
        sockets = {"px6:wx-in": socket(occupant="apollosong-gear-8:out-plug"),
                   "px6:usb-c": socket("usb-c", allowed=["apollosong-gear-9:a"])}
        ready = M.preview(snap, FACTORY, sockets, out)
        self.assertTrue(ready["ready"])
        self.assertTrue(ready["visualOnly"])
        self.assertEqual(ready["nextSerial"], 10)
        self.assertEqual(ready["cords"][0]["mode"], "mono")
        for row, expected in [
            (None, "missing-socket"), (socket("usb-c"), "incompatible-socket"),
            (socket(output="DP-1"), "different-output"), (socket(occupant="unrelated"), "occupied-socket"),
            (socket(exposed=False), "covered-socket"), (socket(allowed=[]), "incompatible-socket"),
        ]:
            candidate = dict(sockets)
            if row is None:
                del candidate["px6:wx-in"]
            else:
                candidate["px6:wx-in"] = row
            found = M.preview(snap, FACTORY, candidate, out)
            self.assertFalse(found["ready"])
            self.assertEqual(found["cords"][0]["ends"][0]["status"], expected)
            self.assertEqual(found["cords"][0]["ends"][0]["socket"], "px6:wx-in")
        self.assertEqual(M.preview(snap, FACTORY, sockets, {})["cords"][1]["ends"][0]["status"], "missing-output")

    def test_duplicate_claims_and_unknown_identity_refused(self):
        out = {"HDMI-A-1": (22, 90)}
        snap = layout(spawn(1,"analog","px6:rad-in"), spawn(2,"analog","px6:rad-in"), spawn(3, "usb-c"))
        snap["cords"][2]["ends"][0]["head"] = "foreign:speaker"
        sockets = {"px6:rad-in": socket()}
        findings = M.preview(snap, FACTORY, sockets, out)
        self.assertEqual([c["ends"][0]["status"] for c in findings["cords"]],
                         ["duplicate-seat", "duplicate-seat", "unknown-cord-identity"])
        snap["cords"][1]["ends"][1]["x"] = 23
        self.assertEqual(M.preview(snap, FACTORY, sockets, out)["cords"][1]["ends"][1]["status"],
                         "parking-outside-output")

    def test_mixer_protocol_previews_without_moving_or_writing(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "owned" / "layouts.json"
            store = M.CordLayouts(path)
            self.assertEqual(M.request(store, {"action":"list"}), {"ok":True,"names":[],"hasDefault":False})
            self.assertFalse(path.exists())
            factory = copy.deepcopy(FACTORY)
            factory["cords"][0]["ends"][1] = dict(head="mediaDeckUnderbodyFreePlug", unplaced=True)
            env = dict(factory=factory, outputs={"HDMI-A-1":(1000,750)},
                       sockets={"hifi:deck-out":socket()})
            result = M.request(store, dict(env, action="preview-factory"))
            self.assertEqual(result["preview"]["cords"][0]["ends"][1]["status"], "unplaced-stock-end")
            self.assertFalse(path.exists())
            M.request(store, {"action":"save-default","layout":FACTORY})
            M.request(store, {"action":"save-named","name":"Bench","layout":layout(spawn(2,"usb-c"))})
            before = path.read_bytes()
            self.assertTrue(M.request(store, dict(env, action="preview-default"))["preview"]["ready"])
            self.assertTrue(M.request(store, dict(env, action="preview-named", name="Bench"))["preview"]["visualOnly"])
            self.assertEqual(path.read_bytes(), before)
            with self.assertRaises(ValueError):
                M.request(store, dict(env, action="apply"))

    def test_symlink_refused(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "layouts.json"
            path.symlink_to(Path(tmp) / "outside.json")
            store = M.CordLayouts(path)
            with self.assertRaises(OSError):
                store.save_default(FACTORY)
            self.assertTrue(path.is_symlink())


if __name__ == "__main__":
    unittest.main()
