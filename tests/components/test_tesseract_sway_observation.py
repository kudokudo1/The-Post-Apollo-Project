import importlib.util
import json
import socket
import struct
import tempfile
import threading
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location(
    "observation", ROOT / "services/tesseract/SwayOutputObservation.py")
observer = importlib.util.module_from_spec(spec)
spec.loader.exec_module(observer)


def output(name="DP-1", x=-1280, scale=1.25, transform="90"):
    return {"name": name, "active": True, "scale": scale, "transform": transform,
            "rect": {"x": x, "y": 0, "width": 864, "height": 1536},
            "layer_shell_surfaces": [
                {"namespace": "shared-name", "layer": "overlay",
                 "extent": {"x": 20, "y": 30, "width": 400, "height": 500}},
                {"namespace": "shared-name", "layer": "top",
                 "extent": {"x": 0, "y": 0, "width": 864, "height": 50}}]}


class ObservationTest(unittest.TestCase):
    def test_output_coordinates_and_ambiguous_namespace(self):
        result = observer.normalize([output(), output("DP-2", 0),
                                     {"name": "DP-3", "active": False},
                                     {"name": "VR-1", "non_desktop": True}])
        self.assertEqual(len(result["outputs"]), 2)
        left = result["outputs"][0]
        self.assertEqual(left["rect"]["x"], -1280)
        self.assertEqual(left["scale"], 1.25)
        self.assertEqual(left["transform"], "90")
        self.assertEqual(left["layers"][0]["extent"]["x"], 20)
        self.assertEqual([l["namespace"] for l in left["layers"]],
                         ["shared-name", "shared-name"])

    def test_unsupported_inventory_distinct_from_empty(self):
        a, b = output(), output("DP-2")
        del a["layer_shell_surfaces"]
        b["layer_shell_surfaces"] = []
        left, right = observer.normalize([a, b])["outputs"]
        self.assertFalse(left["layerInventoryAvailable"])
        self.assertTrue(right["layerInventoryAvailable"])
        self.assertEqual(right["layers"], [])
        a = output()
        a["layer_shell_surfaces"][0]["namespace"] = ""
        self.assertEqual(observer.normalize([a])["outputs"][0]["layers"][0]["namespace"], "")

    def test_reject_malformed_inventory(self):
        for raw in [None, {}, [output(), output()], [dict(output(), scale=True)],
                    [dict(output(), scale=float("nan"))],
                    [dict(output(), rect={"x": 0, "y": 0, "width": 0, "height": 1})],
                    [dict(output(), transform="wrong")],
                    [dict(output(), layer_shell_surfaces=[{}])]]:
            with self.subTest(raw=raw), self.assertRaises(ValueError):
                observer.normalize(raw)

    def exchange(self, frame, fail=False):
        # Real Unix socket, fragmented reply, exact single read-only frame.
        # Not a running compositor; the peer is a controlled test fixture.
        with tempfile.TemporaryDirectory() as d, socket.socket(socket.AF_UNIX) as server:
            path = str(Path(d) / "ipc")
            server.bind(path)
            server.listen(1)
            server.settimeout(3)
            errors, requests = [], []

            def peer():
                try:
                    with server.accept()[0] as conn:
                        conn.settimeout(3)
                        requests.append(observer.receive(conn, 14, observer.time.monotonic()+3))
                        for i in range(0, len(frame), 7):
                            try:
                                conn.sendall(frame[i:i+7])
                            except BrokenPipeError:
                                break
                except Exception as error:
                    errors.append(error)

            worker = threading.Thread(target=peer)
            worker.start()
            try:
                if fail:
                    with self.assertRaises((ValueError, ConnectionError, OSError)):
                        observer.observe(path)
                else:
                    result = observer.observe(path)
                    self.assertEqual(result["outputs"][0]["name"], "DP-1")
            finally:
                worker.join(4)
            self.assertFalse(worker.is_alive())
            self.assertEqual(errors, [])
            self.assertEqual(requests, [struct.pack("=6sII", b"i3-ipc", 0, 3)])

    def test_exact_get_outputs_wire(self):
        body = json.dumps([output()]).encode()
        self.exchange(observer.HEADER.pack(observer.MAGIC, len(body), 3) + body)

    def test_bad_type_and_oversize(self):
        self.exchange(observer.HEADER.pack(observer.MAGIC, 1, 0), fail=True)
        self.exchange(observer.HEADER.pack(observer.MAGIC, observer.MAX_FRAME+1, 3), fail=True)

    def test_truncated(self):
        self.exchange(observer.HEADER.pack(observer.MAGIC, 100, 3) + b"[]", fail=True)

    def test_integration_scope(self):
        shell = (ROOT / "shell.qml").read_text()
        prism = (ROOT / "widgets/PrismW.qml").read_text()
        projector = (ROOT / "widgets/ProjectorW.qml").read_text()
        frame = (ROOT / "components/WindowPanelFrame.qml").read_text()
        chrome = (ROOT / "components/WidgetChrome.qml").read_text()
        menu = (ROOT / "components/TesseractMenu.qml").read_text()
        qml = (ROOT / "services/tesseract/SwayOutputObserver.qml").read_text()
        self.assertEqual(shell.count("TesseractBackend.SwayOutputObserver {"), 1)
        self.assertIn("outputObserver: swayOutputObserver", shell)
        self.assertIn("root.outputObserver.refresh();", prism)
        self.assertIn("outputObserver.outputFor(root.screen.name)", prism)
        self.assertIn("NOT PLACEMENT PROOF", prism)
        self.assertIn("NOT PLACEMENT PROOF", projector)
        self.assertIn("root.outputObserver.refresh();", projector)
        self.assertIn("managedManagementOwnerActive", projector)
        self.assertIn("&& !observationBusy && root.outputObserver", projector)
        self.assertIn("property bool observationSupported: false", frame)
        self.assertIn("property bool observationSupported: false", chrome)
        self.assertIn("onObservationRequested: panelFrame.requestObservation()", frame)
        self.assertIn("onObservationRequested: if (root.observationRequestAvailable)", chrome)
        self.assertNotIn("SwayOutputObserver {", frame)
        self.assertNotIn("SwayOutputObserver {", chrome)
        self.assertIn("property bool observationSupported: false", menu)
        self.assertNotIn("child.observationSupported", menu)
        self.assertIn("onLeftClicked: root.observationRequested()", menu)
        self.assertNotIn("Component.onCompleted", qml)
        self.assertNotIn("repeat: true", qml)
        self.assertIn("if (busy || reader.running) return false", qml)


if __name__ == "__main__":
    unittest.main()
