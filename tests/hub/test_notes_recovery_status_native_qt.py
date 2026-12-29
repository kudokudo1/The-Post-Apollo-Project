#!/usr/bin/env python3
"""Native Qt section + real Notes singleton/bridge + real isolated CLI.

Only Quickshell's process/scope/path primitives are replaced by a Qt QProcess
harness; no fake owner result, no live shell, no credential or NAS access.
"""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time
import unittest

os.environ["QT_QPA_PLATFORM"] = "offscreen"
from PySide6.QtCore import QObject, Property, QProcess, QPoint, QPointF, QUrl, Qt, Signal, Slot
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlComponent, QQmlEngine, qmlRegisterType
from PySide6.QtQuick import QQuickItem, QQuickWindow
from PySide6.QtTest import QTest

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "scripts/notes/json_writer_authority.py"
sys.path.insert(0, str(SCRIPT.parent))
import json_writer_authority as owner

app = QGuiApplication([])
requests = []
replies = []
launches = []


class Collector(QObject):
    streamFinished = Signal()
    textChanged = Signal()

    def __init__(self, parent=None):
        super().__init__(parent)
        self._text = ""

    @Property(str, notify=textChanged)
    def text(self):
        return self._text

    def finish(self, raw):
        self._text = raw.decode("utf-8", errors="strict")
        self.textChanged.emit()
        self.streamFinished.emit()


class Process(QObject):
    started = Signal()
    exited = Signal(int, int)
    runningChanged = Signal()
    stdinEnabledChanged = Signal()
    stdoutChanged = Signal()
    stderrChanged = Signal()

    def __init__(self, parent=None):
        super().__init__(parent)
        self._running = False
        self._stdin = False
        self._stdout = None
        self._stderr = None
        self._child = QProcess(self)
        self._child.started.connect(self.started.emit)
        self._child.finished.connect(self.finish)
        self._current = None

    @Property(bool, notify=runningChanged)
    def running(self):
        return self._running

    @running.setter
    def running(self, value):
        if not value and self._running:
            self._child.kill()

    @Property(bool, notify=stdinEnabledChanged)
    def stdinEnabled(self):
        return self._stdin

    @stdinEnabled.setter
    def stdinEnabled(self, value):
        self._stdin = value
        self.stdinEnabledChanged.emit()

    @Property(QObject, notify=stdoutChanged)
    def stdout(self):
        return self._stdout

    @stdout.setter
    def stdout(self, value):
        self._stdout = value
        self.stdoutChanged.emit()

    @Property(QObject, notify=stderrChanged)
    def stderr(self):
        return self._stderr

    @stderr.setter
    def stderr(self, value):
        self._stderr = value
        self.stderrChanged.emit()

    @Slot("QVariantMap")
    def exec(self, frame):
        command = frame["command"]
        self._running = True
        self.runningChanged.emit()
        launches.append(list(command))
        self._child.start(command[0], command[1:])

    @Slot(str)
    def write(self, frame):
        data = json.loads(frame)
        requests.append(data)
        self._current = data
        self._child.write(frame.encode("utf-8"))
        self._child.closeWriteChannel()

    def finish(self, code, exit_status):
        raw = bytes(self._child.readAllStandardOutput())
        err = bytes(self._child.readAllStandardError())
        if raw:
            replies.append(json.loads(raw))
        self._running = False
        self.runningChanged.emit()
        # Exercise both callback orders on actual subprocess output.
        if self._current and self._current.get("op") == "recovery_status":
            self.exited.emit(code, exit_status.value)
            self._stdout.finish(raw)
        else:
            self._stdout.finish(raw)
            self.exited.emit(code, exit_status.value)
        if self._stderr is not None:
            self._stderr.finish(err)
        self._current = None


qmlRegisterType(Process, "Quickshell.Io", 1, 0, "Process")
qmlRegisterType(Collector, "Quickshell.Io", 1, 0, "StdioCollector")

PRIVATE = "fixture-secret-note-body-739"
DOC = {"version": 4, "nextId": 2, "nextFolderId": 1, "folders": [],
       "notes": [{"id": "n1", "title": "fixture-private-title",
                  "body": PRIVATE, "revision": 1, "createdAtMs": 1,
                  "updatedAtMs": 1, "folderId": None, "favorite": False,
                  "tags": [], "links": []}]}


def text(doc):
    return json.dumps(doc, ensure_ascii=False, indent=2) + "\n"


def drain_until(predicate):
    deadline = time.monotonic() + 8
    while not predicate() and time.monotonic() < deadline:
        QTest.qWait(20)
    assert predicate(), "native status observation timed out"


def files(root):
    return {p.name: p.read_bytes() for p in root.iterdir() if p.is_file()}


def safe(data):
    assert data["owner"] == "notes" and data["statusOnly"] is True
    assert data["backupStatus"] == data["lineageStatus"] == "NOT_INSPECTED"
    assert data["offsiteStatus"] == "NOT_ENROLLED"
    assert data["keyringStatus"] == "NOT_INSPECTED_BY_NOTES"
    for name in ("realGrantActive", "keyringUnlocked", "offsiteBackupVerified",
                 "canRestore", "canWriteNotes", "canCapture", "canDecrypt",
                 "canPreview", "canClear", "liveWriteReady"):
        assert data[name] is False
    encoded = json.dumps(data)
    assert PRIVATE not in encoded and "fixture-private-title" not in encoded
    assert "sourceHash" not in data and "note" not in data


def actual_cli(root, expected, source=None):
    frame = json.dumps({"id": "1", "op": "recovery_status",
                        "expected": expected, "source": source}) + "\n"
    return subprocess.run([sys.executable, "-I", "-B", str(SCRIPT), str(root)],
                          input=frame, text=True, capture_output=True, timeout=10)


with tempfile.TemporaryDirectory(prefix="pa-notes-recovery-native-") as d:
    temp = Path(d)
    data = temp / "notes-data"
    data.mkdir(mode=0o700)
    # CLI without a loaded owner must refuse initialization.
    direct = actual_cli(data, "ABSENT")
    assert direct.returncode == 0
    result = json.loads(direct.stdout)["data"]
    assert result["sourceStatus"] == "JSON_AUTHORITY_NOT_INITIALIZED"
    safe(result)
    assert not list(data.iterdir())
    expected = owner.save(data, owner.load(data)["sourceHash"], text(DOC))["sourceHash"]
    initial = files(data)
    direct = actual_cli(data, expected)
    assert direct.returncode == 0
    result = json.loads(direct.stdout)["data"]
    assert result["sourceStatus"] == "JSON_REVIEWED_SOURCE"
    safe(result)
    assert expected not in json.dumps(result)
    assert files(data) == initial
    denied = actual_cli(data, expected, {"backupPath": str(data)})
    assert denied.returncode != 0 and not denied.stdout
    assert files(data) == initial
    # Only QML infrastructure is shimmed, pointing at explicit synthetic data.
    imports = temp / "imports"
    qu = imports / "Quickshell"
    qu.mkdir(parents=True)
    (qu / "qmldir").write_text("module Quickshell\nScope 1.0 Scope.qml\nsingleton Quickshell 1.0 Quickshell.qml\n")
    (qu / "Scope.qml").write_text("import QtQuick\nQtObject { default property list<QtObject> children }")
    (qu / "Quickshell.qml").write_text(
        "pragma Singleton\nimport QtQuick\nQtObject {\n"
        "readonly property string dataDir: " + json.dumps(str(data)) + "\n"
        "function shellPath(path) { return " + json.dumps(str(ROOT)) + " + '/' + path; }\n}")
    # The full hub qmldir also advertises unrelated TASKS FileView and
    # media singletons. Load the exact Notes owner/bridge/policy bytes in
    # an isolated minimal module; no unrelated service is instantiated.
    hub_import = imports / "qs/services/hub"
    hub_import.mkdir(parents=True)
    for name in ("ApolloHubNotesStore.qml", "NotesJsonWriterBridge.qml",
                 "ApolloHubNotesPolicy.js", "NotesRecoveryStatusPolicy.js"):
        (hub_import / name).write_bytes((ROOT / "services/hub" / name).read_bytes())
    (hub_import / "qmldir").write_text(
        "module qs.services.hub\nsingleton ApolloHubNotesStore 1.0 ApolloHubNotesStore.qml\n"
        "NotesJsonWriterBridge 1.0 NotesJsonWriterBridge.qml\n")
    engine = QQmlEngine()
    engine.addImportPath(str(imports))
    component = QQmlComponent(engine)
    component.setData(b"""
import QtQuick
import "../../widgets/tasks"
import qs.services.hub as Hub
Window {
    width: 620; height: 330; visible: true
    property var ownerStore: Hub.ApolloHubNotesStore
    NotesRecoveryStatusSection {
        id: section
        objectName: "section"
        width: parent.width - 20
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.margins: 10
        notesStore: Hub.ApolloHubNotesStore
    }
}
""", QUrl.fromLocalFile(str(ROOT / "tests/hub/notes_recovery_status_fixture.qml")))
    assert component.isReady(), [e.toString() for e in component.errors()]
    window = component.create()
    assert isinstance(window, QQuickWindow), [e.toString() for e in component.errors()]
    store = window.property("ownerStore")
    section = window.findChild(QObject, "section")
    button = window.findChild(QQuickItem, "checkNotesRecoveryStatus")
    assert store is not None and section is not None and button is not None
    QTest.qWait(100)
    assert not button.property("available")
    assert not launches and not requests
    def report():
        value = section.property("report")
        return value.toVariant() if hasattr(value, "toVariant") else value
    def click():
        pos = button.mapToScene(QPointF(button.width()/2, button.height()/2))
        QTest.mouseClick(window, Qt.MouseButton.LeftButton,
                         Qt.KeyboardModifier.NoModifier,
                         QPoint(round(pos.x()), round(pos.y())))
    click()
    QTest.qWait(100)
    assert not launches and files(data) == initial
    assert store.reloadFromDisk()
    drain_until(lambda: store.property("storageState") == "ready" and button.property("available"))
    assert [r["op"] for r in requests] == ["load"]
    assert report()["sourceLabel"] == "NOTES SOURCE // NOT CHECKED"
    click()
    drain_until(lambda: len(replies) == 2 and not store.property("recoveryStatusBusy"))
    assert [r["op"] for r in requests] == ["load", "recovery_status"]
    assert requests[-1]["source"] is None and requests[-1]["expected"] == expected
    status = replies[-1]["data"]
    safe(status)
    assert report()["sourceLabel"] == "NOTES SOURCE // LAST CHECK VERIFIED"
    assert files(data) == initial
    # An external, cooperative owner edit invalidates the previous reviewed
    # digest. No status request retries, auto-loads, or writes the notebook.
    newer = json.loads(text(DOC))
    newer["notes"][0]["body"] = "fixture changed"
    newer["notes"][0]["revision"] = 2
    newer["notes"][0]["updatedAtMs"] = 2
    next_sha = owner.save(data, expected, text(newer))["sourceHash"]
    changed = files(data)
    click()
    drain_until(lambda: len(replies) == 3 and not store.property("recoveryStatusBusy"))
    assert replies[-1]["data"]["sourceStatus"] == "SOURCE_CHANGED"
    safe(replies[-1]["data"])
    assert report()["sourceLabel"] == "NOTES SOURCE // CHANGED"
    QTest.qWait(100)
    assert files(data) == changed and len(requests) == 3
    assert store.reloadFromDisk()
    drain_until(lambda: store.property("storageState") == "ready"
                and button.property("available") and len(replies) == 4)
    assert report()["sourceLabel"] == "NOTES SOURCE // NOT CHECKED"
    click()
    drain_until(lambda: len(replies) == 5 and not store.property("recoveryStatusBusy"))
    assert requests[-1]["expected"] == next_sha
    assert replies[-1]["data"]["sourceStatus"] == "JSON_REVIEWED_SOURCE"
    assert files(data) == changed and len(launches) == 5
    assert all(cmd == ["/usr/bin/python3", "-I", "-B", str(SCRIPT), str(data)] for cmd in launches)
    safe(replies[-1]["data"])
    window.close()
    window.deleteLater()
    QTest.qWait(20)

print("Native Notes recovery section pointer → actual singleton → exact writer CLI → sanitized labels PASS")
