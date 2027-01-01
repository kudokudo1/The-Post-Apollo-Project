#!/usr/bin/env python3
"""Native Qt section + real Notes singleton/bridge + real isolated CLI.

Only Quickshell's process/scope/path primitives are replaced by a Qt QProcess
harness; no fake owner result, no live shell, no credential or NAS access.
"""
import json
import importlib.util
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
picker_choices = []
picker_replies = []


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
        self._is_picker = False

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
        self._is_picker=command[-1]=="--notes-inspect-uri-stdin"
        if self._is_picker:
            assert command==["/usr/bin/python3","-B",str(ROOT/"scripts/media/hifi_choose_directory.py"),"--notes-inspect-uri-stdin"]
        self._child.start(command[0],command[1:])

    @Slot(str)
    def write(self, frame):
        data = json.loads(frame)
        if not self._is_picker:requests.append(data)
        self._current = data
        self._child.write(frame.encode("utf-8"))
        self._child.closeWriteChannel()

    def finish(self, code, exit_status):
        raw = bytes(self._child.readAllStandardOutput())
        err = bytes(self._child.readAllStandardError())
        if self._is_picker:
            picker_replies.append((code, json.loads(raw) if raw else None))
        elif raw:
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
        self._is_picker = False


class SelectionFixture(QObject):
    @Slot(result=str)
    def nextChoice(self):
        selected=picker_choices.pop(0)
        if selected is None:
            picker_replies.append((1,None));return ""
        return Path(selected).as_uri()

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
    return {str(p.relative_to(root)): p.read_bytes() for p in root.rglob("*") if p.is_file()}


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


def actual_cli(root, expected, source=None, op="recovery_status"):
    frame = json.dumps({"id": "1", "op": op,
                        "expected": expected, "source": source}) + "\n"
    return subprocess.run([sys.executable, "-I", "-B", str(SCRIPT), str(root)],
                          input=frame, text=True, capture_output=True, timeout=10)


with tempfile.TemporaryDirectory(prefix="notes-detached-fixture-native-",dir=os.environ.get("PA_NOTES_DESTINATION_TEST_ROOT",str(ROOT))) as d:
    temp = Path(d)
    data = temp / "owner"
    data.mkdir(mode=0o700)
    # CLI without a loaded owner must refuse initialization.
    direct = actual_cli(data, "ABSENT")
    assert direct.returncode == 0
    result = json.loads(direct.stdout)["data"]
    assert result["sourceStatus"] == "JSON_AUTHORITY_NOT_INITIALIZED"
    safe(result)
    assert not list(data.iterdir())
    scope=actual_cli(data,"ABSENT",op="capture_scope_review")
    assert scope.returncode==0
    status=json.loads(scope.stdout)["data"]
    assert status["sourceStatus"]=="JSON_AUTHORITY_NOT_INITIALIZED"
    assert status["captureScopeStatus"]=="NOT_INSPECTED" and status["snapshotBytes"]==0
    assert not list(data.iterdir())
    empty=owner.load(data)["sourceHash"]
    assert empty=="ABSENT"
    empty_files=files(data)
    result=json.loads(actual_cli(data,empty,op="capture_scope_review").stdout)["data"]
    assert result["sourceStatus"]=="JSON_SOURCE_EMPTY"
    assert result["captureScopeStatus"]=="JSON_ASSET_SCOPE_REVIEWED" and result["snapshotBytes"]>0
    assert files(data)==empty_files
    with owner.ownership(data,initialize=False):
        result=json.loads(actual_cli(data,empty,op="capture_scope_review").stdout)["data"]
        assert result["sourceStatus"]=="JSON_OWNER_BUSY"
        assert result["captureScopeStatus"]=="NOT_INSPECTED" and result["snapshotBytes"]==0
    assert files(data)==empty_files
    # Separate synthetic strict owner exercises the already released marker,
    # using the existing explicit fixture preactivation path.
    strict_root=temp/"strict-data"
    strict_root.mkdir(mode=0o700)
    strict_hash=owner.save(strict_root,owner.load(strict_root)["sourceHash"],text(DOC))["sourceHash"]
    receipt=owner.prepare_attachment_backup_candidate(strict_root,strict_hash)
    owner.activate_from_backup_candidate(strict_root,strict_hash,receipt["backupHash"])
    strict_files=files(strict_root)
    result=json.loads(actual_cli(strict_root,strict_hash,op="capture_scope_review").stdout)["data"]
    assert result["sourceStatus"]=="JSON_REVIEWED_SOURCE" and result["captureScopeStatus"]=="JSON_ASSET_SCOPE_REVIEWED"
    assert files(strict_root)==strict_files
    expected = owner.save(data, empty, text(DOC))["sourceHash"]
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
    (imports/"qs/components").symlink_to(ROOT/"components",target_is_directory=True)
    engine = QQmlEngine()
    engine.addImportPath(str(imports))
    selection_fixture=SelectionFixture()
    engine.rootContext().setContextProperty("selectionFixture",selection_fixture)
    component = QQmlComponent(engine)
    component.setData(b"""
import QtQuick
import "../../widgets/tasks"
import qs.services.hub as Hub
import qs.components as Picker
Window {
    QtObject{id:fixturePicker;property var lease:null
        function ownsGeneralPicker(owner){return lease&&lease.owner===owner}
        function cancelGeneralPick(owner,notify){if(!ownsGeneralPicker(owner))return false;const q=lease;lease=null;if(notify)q.canceled();return true}
        function beginGeneralPick(owner,spec,accepted,canceled){if(lease||spec.mode!=="directory"||spec.extensions.length)return false;const q={owner:owner,accepted:accepted,canceled:canceled};lease=q;Qt.callLater(()=>{if(lease!==q)return;lease=null;const uri=selectionFixture.nextChoice();if(uri)q.accepted([uri]);else q.canceled();});return true}
    }
    Component.onCompleted:Picker.CredenzaFilePicker.endpoint=fixturePicker
    width: 620; height: 2460; visible: true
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
    capture_button=window.findChild(QQuickItem,"reviewNotesCaptureScope")
    assert capture_button is not None and not capture_button.property("available")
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
    # Actual scope review path uses same owner, with a genuine synthetic
    # verified asset, no newly persisted receipt or destination.
    svg=b'<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><rect x="0" y="0" width="10" height="10" fill="#ff0000"/></svg>'
    asset=owner.import_attachment_candidate(data,next_sha,"svg",svg)["ref"]
    exact=files(data)
    with owner.ownership(data,initialize=False) as marker:
        expected_bytes=len(owner.read_general_capture_snapshot_locked(data,next_sha,marker))
    assert files(data)==exact
    def capture_report():
        value=section.property("captureReport")
        return value.toVariant() if hasattr(value,"toVariant") else value
    def capture_click():
        pos=capture_button.mapToScene(QPointF(capture_button.width()/2,capture_button.height()/2))
        QTest.mouseClick(window, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier,
                         QPoint(round(pos.x()),round(pos.y())))
    assert capture_button.property("available")
    capture_click()
    drain_until(lambda:len(replies)==6 and not store.property("captureReviewBusy"))
    assert requests[-1]["op"]=="capture_scope_review" and requests[-1]["expected"]==next_sha
    assert requests[-1]["source"] is None
    reviewed=replies[-1]["data"]
    safe(reviewed)
    assert reviewed["sourceStatus"]=="JSON_REVIEWED_SOURCE"
    assert reviewed["captureScopeStatus"]=="JSON_ASSET_SCOPE_REVIEWED" and reviewed["snapshotBytes"]==expected_bytes and expected_bytes>len(svg)
    assert capture_report()["label"]=="CAPTURE SCOPE // REVIEWED (NOT SAVED)"
    assert capture_report()["destinationLabel"]=="DESTINATION // NOT SELECTED OR ENROLLED"
    assert capture_report()["canCapture"] is False and capture_report()["canRestore"] is False
    assert next_sha not in json.dumps(reviewed) and asset not in json.dumps(reviewed)
    assert files(data)==exact
    denied=actual_cli(data,next_sha,{"path":str(data)},op="capture_scope_review")
    assert denied.returncode!=0 and not denied.stdout and files(data)==exact
    # Damaged asset cannot be misreported as a reviewed snapshot. Source is
    # still unchanged and independently confirmed; no auto repair/write.
    entry=data/"assets"/asset[6:]
    entry.write_bytes(b"invalid synthetic bytes")
    damaged=files(data)
    capture_click()
    drain_until(lambda:len(replies)==7 and not store.property("captureReviewBusy"))
    assert replies[-1]["data"]["sourceStatus"]=="JSON_REVIEWED_SOURCE"
    assert replies[-1]["data"]["captureScopeStatus"]=="JSON_ASSET_SCOPE_REVIEW_REQUIRED"
    assert replies[-1]["data"]["snapshotBytes"]==0
    assert capture_report()["label"]=="CAPTURE SCOPE // ASSET REVIEW REQUIRED"
    assert files(data)==damaged
    entry.write_bytes(svg)
    final=files(data)
    assert store.requestCaptureScopeReview()
    assert not store.requestCaptureScopeReview()
    assert not store.requestRecoveryStatusCheck()
    drain_until(lambda:len(replies)==8 and not store.property("captureReviewBusy"))
    assert capture_report()["label"]=="CAPTURE SCOPE // REVIEWED (NOT SAVED)"
    assert store.reloadFromDisk()
    drain_until(lambda:len(replies)==9 and capture_button.property("available"))
    assert capture_report()["label"]=="CAPTURE SCOPE // NOT REVIEWED"
    assert files(data)==final
    # External source changes require explicit reload; no auto retry.
    newer["notes"][0]["body"]="third fixture source"
    newer["notes"][0]["revision"]=3
    newer["notes"][0]["updatedAtMs"]=3
    owner.save(data,next_sha,text(newer))
    latest=files(data)
    capture_click()
    drain_until(lambda:len(replies)==10 and not store.property("captureReviewBusy"))
    assert replies[-1]["data"]["sourceStatus"]=="SOURCE_CHANGED"
    assert replies[-1]["data"]["captureScopeStatus"]=="NOT_INSPECTED"
    assert capture_report()["label"]=="CAPTURE SCOPE // SOURCE NOT CONFIRMED"
    assert files(data)==latest and len(launches)==10
    # Current source must again be explicitly reviewed before choosing.
    assert store.reloadFromDisk()
    drain_until(lambda:len(replies)==11 and capture_button.property("available"))
    capture_click()
    drain_until(lambda:len(replies)==12 and not store.property("captureReviewBusy"))
    source_hash=requests[-1]["expected"]
    dest_button=window.findChild(QQuickItem,"chooseNotesCaptureDestination")
    assert dest_button is not None and dest_button.property("available")
    def dest_click():
        pos=dest_button.mapToScene(QPointF(dest_button.width()/2,dest_button.height()/2))
        QTest.mouseClick(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,
                         QPoint(round(pos.x()),round(pos.y())))
    def dest_report():
        value=section.property("destinationReport")
        return value.toVariant() if hasattr(value,"toVariant") else value
    # CI checkout and explicit local scratch root are actual disk-backed
    # filesystems; do not pretend tmpfs is a PC backup destination.
    disk_root=os.environ.get("PA_NOTES_DESTINATION_TEST_ROOT",str(ROOT))
    with tempfile.TemporaryDirectory(prefix="notes-destination-native-",dir=disk_root) as target:
        target=Path(target).resolve()
        good=temp/"pc-backups";good.mkdir(mode=0o700)
        marker=good/"existing-fictional-file";marker.write_bytes(b"preserve me")
        before=files(good)
        # Existing GTK chooser mechanics, with only GUI primitive substituted:
        # destination-specific title, one existing local folder, no creation.
        picker_spec=importlib.util.spec_from_file_location("directory_picker",ROOT/"scripts/media/hifi_choose_directory.py")
        picker_module=importlib.util.module_from_spec(picker_spec);picker_spec.loader.exec_module(picker_module)
        def exercise_chooser(notes):
            calls={}
            class Dialog:
                def __init__(self,**kwargs): calls.update(kwargs)
                def add_buttons(self,*args): calls["buttons"]=args
                def set_default_response(self,value): calls["default"]=value
                def set_local_only(self,value): calls["local"]=value
                def set_select_multiple(self,value): calls["multiple"]=value
                def set_create_folders(self,value): calls["create"]=value
                def set_current_folder(self,value): calls["start"]=value
                def run(self): return 1
                def get_filename(self): return str(good)
                def destroy(self): calls["destroy"]=True
            class Gtk:
                FileChooserDialog=Dialog
                class FileChooserAction: SELECT_FOLDER=7
                class ResponseType: CANCEL=0; OK=1
            if notes:
                status,selected=picker_module.choose(Gtk,None,"Choose an existing private Notes backup folder",
                    "post-apollo-notes-backup-folder")
                assert "Notes backup" in calls["title"] and "start" not in calls
            else:
                status,selected=picker_module.choose(Gtk,str(good))
                assert "Hi-Fi" in calls["title"] and calls["start"]==str(good)
            assert status==0 and selected==str(good) and calls["local"] is True
            assert calls["multiple"] is False and calls["create"] is False and calls["destroy"]
        exercise_chooser(True);exercise_chooser(False)
        picker_choices.append(good)
        dest_click()
        drain_until(lambda:len(replies)==13 and not store.property("destinationReviewBusy"))
        assert picker_replies[-1]==(0,{"version":1,"folder":str(good)})
        assert requests[-1]["op"]=="capture_destination_review" and requests[-1]["source"]==str(good)
        selected=replies[-1]["data"]
        assert selected["destinationStatus"]=="PC_LOCAL_DIRECTORY_REVIEWED",selected
        assert selected["path"]==str(good) and selected["directoryIdentity"]["inode"]==str(good.stat().st_ino)
        safe(selected["scope"])
        assert dest_report()["label"]=="PC LOCAL // DIRECTORY REVIEWED"
        assert str(good) in dest_report()["detail"]
        assert dest_report()["canCapture"] is False and dest_report()["canRestore"] is False
        assert files(data)==latest and files(good)==before
        QTest.qWait(150)
        plan_button=window.findChild(QQuickItem,"reviewNotesEnrollmentPlan")
        plan_panel=window.findChild(QQuickItem,"notesEnrollmentPlanReview")
        assert plan_button is not None and plan_button.property("available") and not plan_panel.isVisible()
        def plan_click():
            pos=plan_button.mapToScene(QPointF(plan_button.width()/2,plan_button.height()/2))
            QTest.mouseClick(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,
                             QPoint(round(pos.x()),round(pos.y())))
            QTest.qWait(80)
        before_launches=len(launches)
        plan_click()
        assert plan_panel.isVisible(), (section.property("enrollmentPlanOpen"),plan_button.mapToScene(QPointF(plan_button.width()/2,plan_button.height()/2)),plan_button.width(),plan_button.height(),window.width(),window.height(), section.property("enrollmentPlan").toVariant())
        preview=section.property("enrollmentPlan")
        preview=preview.toVariant() if hasattr(preview,"toVariant") else preview
        assert preview["label"]=="ENROLLMENT PLAN // REVIEW ONLY"
        assert preview["retention"]=="RETENTION // APPEND ONLY; NO AUTOMATIC DELETE"
        assert not any(preview[k] for k in ("canEnroll","canCapture","canDelete","canRestore"))
        assert len(launches)==before_launches and files(data)==latest and files(good)==before
        plan_click();assert not plan_panel.isVisible()
        plan_click();assert plan_panel.isVisible()
        # Cancel explicitly: no review request and no retained false identity.
        picker_choices.append(None);dest_click()
        drain_until(lambda:len(picker_replies)==2 and not store.property("destinationReviewBusy"))
        assert len(replies)==13 and dest_report()["label"]=="PC LOCAL // NOT SELECTED"
        assert not plan_panel.isVisible()
        # Group/world-readable or writable is not a private owner target.
        public=target/"public";public.mkdir(mode=0o755)
        picker_choices.append(public);dest_click()
        drain_until(lambda:len(replies)==14 and not store.property("destinationReviewBusy"))
        refused=replies[-1]["data"]
        assert refused["destinationStatus"]=="DESTINATION_PRIVATE_REQUIRED"
        assert refused["path"] is None and refused["directoryIdentity"] is None
        assert not list(public.iterdir())
        # Replaced folder receives a new exact identity, not old custody.
        held=target/"held";good.rename(held);good.mkdir(mode=0o700)
        picker_choices.append(good);dest_click()
        drain_until(lambda:len(replies)==15 and not store.property("destinationReviewBusy"))
        replacement=replies[-1]["data"]
        assert replacement["destinationStatus"]=="PC_LOCAL_DIRECTORY_REVIEWED"
        assert replacement["directoryIdentity"]!=selected["directoryIdentity"]
        assert files(held)==before and not list(good.iterdir())
        link=target/"redirect";link.symlink_to(good,target_is_directory=True)
        direct=json.loads(actual_cli(data,source_hash,str(link),op="capture_destination_review").stdout)["data"]
        assert direct["destinationStatus"]=="DESTINATION_CANONICAL_REQUIRED" and direct["path"] is None
        direct=json.loads(actual_cli(data,source_hash,str(data),op="capture_destination_review").stdout)["data"]
        assert direct["destinationStatus"]=="DESTINATION_NOT_INDEPENDENT"
        direct=json.loads(actual_cli(data,"0"*64,str(good),op="capture_destination_review").stdout)["data"]
        assert direct["destinationStatus"]=="SCOPE_REVIEW_REQUIRED" and direct["scope"]["sourceStatus"]=="SOURCE_CHANGED"
        assert direct["path"] is None and direct["directoryIdentity"] is None
        if Path("/dev/shm").is_dir():
            with tempfile.TemporaryDirectory(prefix="notes-not-disk-",dir="/dev/shm") as ram:
                direct=json.loads(actual_cli(data,source_hash,ram,op="capture_destination_review").stdout)["data"]
                assert direct["destinationStatus"]=="DESTINATION_LOCALITY_UNCONFIRMED"
                assert not list(Path(ram).iterdir())
        assert files(data)==latest and files(held)==before and not list(good.iterdir())
        # A source reload retires the point-in-time destination review.
        assert store.reloadFromDisk()
        drain_until(lambda:len(replies)==16 and capture_button.property("available"))
        assert dest_report()["label"]=="PC LOCAL // REVIEW CAPTURE SCOPE FIRST"
        # Actual UI pointer → owner plan → separate confirmed marker/receipt.
        capture_click()
        drain_until(lambda:len(replies)==17 and not store.property("captureReviewBusy"))
        picker_choices.append(good);dest_click()
        drain_until(lambda:len(replies)==18 and not store.property("destinationReviewBusy"))
        QTest.qWait(150)
        if not plan_panel.isVisible():
            plan_click()
        drain_until(lambda:plan_panel.isVisible() and store.property("canPrepareEnrollment"))
        def click_enrollment(name):
            QTest.qWait(150)
            button=window.findChild(QQuickItem,name)
            assert button is not None and button.isVisible() and button.property("available"), name
            pos=button.mapToScene(QPointF(button.width()/2,button.height()/2))
            QTest.mouseClick(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,
                             QPoint(round(pos.x()),round(pos.y())))
            QTest.qWait(80)
        click_enrollment("prepareExactNotesEnrollment")
        drain_until(lambda:len(replies)==19 and not store.property("enrollmentBusy"))
        assert replies[-1]["ok"] and requests[-1]["op"]=="pc_enrollment_prepare", replies[-1]
        assert files(data)==latest and not list(good.iterdir())
        click_enrollment("confirmExactNotesEnrollment")
        drain_until(lambda:len(replies)==20 and not store.property("enrollmentBusy"))
        assert replies[-1]["ok"] and replies[-1]["data"]["status"]=="ENROLLED",replies[-1]
        assert requests[-1]["op"]=="pc_enrollment_confirm"
        import pc_destination_enrollment as enrollment
        assert set(files(data))-set(latest)=={enrollment.ATTEMPT,enrollment.RECEIPT}
        assert set(files(good))=={enrollment.MARKER}
        assert all(files(data)[k]==v for k,v in latest.items())
        assert not store.property("canConfirmEnrollment")
        # New subprocess, unchanged receipt and marker bytes.
        enrolled=files(data);marked=files(good)
        click_enrollment("checkNotesEnrollmentStatus")
        drain_until(lambda:len(replies)==21 and not store.property("enrollmentBusy"))
        assert replies[-1]["data"]["status"]=="ENROLLED"
        assert files(data)==enrolled and files(good)==marked
        # Actual history: no writes during check or preparation; only an
        # independent confirmation may write a generation.
        import pc_backup_history as history
        click_enrollment("checkNotesHistory")
        drain_until(lambda:len(replies)==22 and not store.property("historyBusy"))
        assert replies[-1]["data"]["status"]=="EMPTY",replies[-1]
        click_enrollment("prepareNotesHistory")
        drain_until(lambda:len(replies)==23 and not store.property("historyBusy"))
        assert replies[-1]["ok"],replies[-1]
        assert files(data)==enrolled and files(good)==marked
        click_enrollment("confirmNotesHistory")
        drain_until(lambda:len(replies)==24 and not store.property("historyBusy"))
        first=replies[-1]["data"]
        assert first["status"]=="VERIFIED" and first["sequence"]==1,first
        firstfiles=files(good)
        # Actual canonical owner edit; existing historical receipt is untouched.
        newest=json.loads(owner.current(data))
        newest["notes"][0].update(body="fourth synthetic source",revision=4,updatedAtMs=4)
        owner.save(data,source_hash,text(newest))
        assert store.reloadFromDisk()
        drain_until(lambda:len(replies)==25 and capture_button.property("available"))
        click_enrollment("prepareNotesHistory")
        drain_until(lambda:len(replies)==26 and not store.property("historyBusy"))
        assert replies[-1]["ok"],replies[-1]
        assert files(good)==firstfiles
        click_enrollment("confirmNotesHistory")
        drain_until(lambda:len(replies)==27 and not store.property("historyBusy"))
        second=replies[-1]["data"]
        assert second["status"]=="VERIFIED" and second["sequence"]==2,second
        assert all(files(good)[k]==v for k,v in firstfiles.items())
        click_enrollment("previousNotesGeneration")
        drain_until(lambda:len(replies)==28 and not store.property("historyBusy"))
        assert replies[-1]["data"]["receiptSha256"]==first["receiptSha256"]
        # Actual selected recovery preview compares historical/current source
        # and full retained asset inventory, with no mutation on either side.
        recovery_before=files(data);destination_before=files(good)
        click_enrollment("previewNotesRecoveryGeneration")
        drain_until(lambda:len(replies)==29 and not store.property("recoveryPreviewBusy"))
        preview=replies[-1]["data"]
        assert preview["status"]=="VERIFIED_PREVIEW" and preview["receiptSha256"]==first["receiptSha256"],preview
        assert preview["comparison"]["notes"]["changed"]==1
        assert preview["comparison"]["assetInventoryExact"] is True
        assert preview["comparison"]["assets"]["backup"]==1
        assert preview["comparison"]["sourceExact"] is False
        assert not preview["canRestore"] and not preview["canWrite"] and not preview["canDelete"]
        panel=window.findChild(QQuickItem,"notesRecoveryPreviewResult")
        QTest.qWait(100)
        assert panel.isVisible()
        displayed=[str(item.property("text") or "") for item in panel.childItems()]
        assert any("HISTORICAL DIFFERENCE" in line for line in displayed),displayed
        assert any("NOTES // CURRENT 1 / BACKUP 1" in line and "CHANGED 1" in line for line in displayed),displayed
        assert any("NO RESTORE" in line for line in displayed),displayed
        assert files(data)==recovery_before and files(good)==destination_before
        click_enrollment("nextNotesGeneration")
        drain_until(lambda:len(replies)==30 and not store.property("historyBusy"))
        assert replies[-1]["data"]["receiptSha256"]==second["receiptSha256"]
        assert not panel.isVisible()
        click_enrollment("previewNotesRecoveryGeneration")
        drain_until(lambda:len(replies)==31 and not store.property("recoveryPreviewBusy"))
        preview=replies[-1]["data"]
        assert preview["status"]=="VERIFIED_PREVIEW" and preview["receiptSha256"]==second["receiptSha256"]
        assert preview["comparison"]["snapshotExact"] is True
        assert preview["comparison"]["notes"]["same"]==1
        assert not store.property("canBuildRecoveryPlan")
        assert files(data)==recovery_before and files(good)==destination_before
        # Third confirmed fixture generation makes the audit a true two-batch
        # operation; only the explicitly corrupted historical first fails.
        click_enrollment("prepareNotesHistory")
        drain_until(lambda:len(replies)==32 and not store.property("historyBusy"))
        click_enrollment("confirmNotesHistory")
        drain_until(lambda:len(replies)==33 and not store.property("historyBusy"))
        third=replies[-1]["data"]
        assert third["status"]=="VERIFIED" and third["sequence"]==3,third
        firstartifact=good/first["generation"]/history.SNAPSHOT
        firstartifact.write_bytes(firstartifact.read_bytes()[:-1]+b" ")
        audited_owner=files(data);audited_destination=files(good)
        click_enrollment("startNotesHistoryAudit")
        drain_until(lambda:len(replies)==34 and not store.property("historyAuditBusy"))
        audit=replies[-1]["data"]
        assert audit["status"]=="BATCH" and audit["nextSequence"]==3,audit
        assert [r["status"] for r in audit["results"]]==["FAILED","VERIFIED"]
        assert store.property("historyAuditVerified")==1 and store.property("historyAuditFailed")==1
        QTest.qWait(100)
        label=window.findChild(QQuickItem,"notesHistoryAuditStatus")
        assert "NOT YET CHECKED 1" in label.property("text"),label.property("text")
        assert "FAILED 1" in label.property("text")
        assert files(data)==audited_owner and files(good)==audited_destination
        # Preview alone is not enough while the exact selected third
        # generation remains unchecked in the current audit.
        click_enrollment("previewNotesRecoveryGeneration")
        drain_until(lambda:len(replies)==35 and not store.property("recoveryPreviewBusy"))
        assert replies[-1]["data"]["receiptSha256"]==third["receiptSha256"]
        assert not store.property("canBuildRecoveryPlan")
        click_enrollment("nextNotesHistoryAudit")
        drain_until(lambda:len(replies)==36 and not store.property("historyAuditBusy"))
        audit=replies[-1]["data"]
        assert audit["nextSequence"] is None and audit["results"][0]["receiptSha256"]==third["receiptSha256"]
        assert store.property("historyAuditVerified")==2 and store.property("historyAuditFailed")==1
        QTest.qWait(100)
        assert "NOT YET CHECKED 0" in label.property("text") and "FAILED 1" in label.property("text")
        assert files(data)==audited_owner and files(good)==audited_destination
        click_enrollment("prepareNotesRecoveryPlan")
        drain_until(lambda:len(replies)==37 and not store.property("recoveryPlanBusy"))
        planned=replies[-1]["data"]
        assert planned["status"]=="VERIFIED_PLAN" and planned["plan"]["receiptSha256"]==third["receiptSha256"],planned
        assert planned["plan"]["auditAnchor"]==audit["anchor"]
        assert planned["plan"]["preserveCurrent"] and planned["plan"]["preserveHistory"]
        assert planned["plan"]["targetSelected"] is False
        assert not planned["canRestore"] and not planned["canWrite"] and not planned["canDelete"]
        planpanel=window.findChild(QQuickItem,"notesRecoveryPlanResult")
        QTest.qWait(100)
        assert planpanel.isVisible()
        shown=[str(item.property("text") or "") for item in planpanel.childItems()]
        assert any("DETACHED CANDIDATE ONLY" in line for line in shown),shown
        assert any("PRESERVE CURRENT NOTES AND ALL BACKUP GENERATIONS" in line for line in shown),shown
        click_enrollment("prepareNotesRecoveryPlan")
        drain_until(lambda:len(replies)==38 and not store.property("recoveryPlanBusy"))
        assert replies[-1]["data"]==planned
        assert files(data)==audited_owner and files(good)==audited_destination
        # Earlier audit batch verified generation 2; selecting it retires
        # the old plan and creates a distinct exact recipe only on request.
        click_enrollment("previousNotesGeneration")
        drain_until(lambda:len(replies)==39 and not store.property("historyBusy"))
        assert not planpanel.isVisible()
        click_enrollment("previewNotesRecoveryGeneration")
        drain_until(lambda:len(replies)==40 and not store.property("recoveryPreviewBusy"))
        click_enrollment("prepareNotesRecoveryPlan")
        drain_until(lambda:len(replies)==41 and not store.property("recoveryPlanBusy"))
        earlier=replies[-1]["data"]
        assert earlier["status"]=="VERIFIED_PLAN" and earlier["plan"]["receiptSha256"]==second["receiptSha256"]
        assert earlier["planSha256"]!=planned["planSha256"]
        assert files(data)==audited_owner and files(good)==audited_destination
        # Explicit target chooser: actual owner review only, never a
        # materializer. Independent sibling accepted, archive itself held.
        independent=temp/"recovery-target";independent.mkdir(mode=0o700)
        picker_choices.append(independent)
        click_enrollment("chooseNotesRecoveryTarget")
        drain_until(lambda:len(replies)==42 and not store.property("recoveryTargetBusy"))
        reviewed_target=replies[-1]["data"]
        assert reviewed_target["status"]=="VERIFIED_TARGET",reviewed_target
        assert reviewed_target["target"]["path"]==str(independent)
        assert reviewed_target["target"]["planSha256"]==earlier["planSha256"]
        assert not reviewed_target["canMaterialize"] and not reviewed_target["canWrite"]
        targetpanel=window.findChild(QQuickItem,"notesRecoveryTargetResult")
        QTest.qWait(100)
        assert targetpanel.isVisible()
        labels=[str(item.property("text") or "") for item in targetpanel.childItems()]
        assert any("VERIFIED DETACHED TARGET" in line for line in labels),labels
        assert any("NO CHILD CREATED" in line for line in labels),labels
        assert not list(independent.iterdir()) and files(data)==audited_owner and files(good)==audited_destination
        assert requests[-1]["op"]=="pc_recovery_target_review"
        # Explicit inert acknowledgement does not materialize anything.
        click_enrollment("acknowledgeNotesRecoveryCopyReview")
        drain_until(lambda:len(replies)==43 and not store.property("recoveryCopyReviewBusy"))
        ack=replies[-1]["data"]
        assert ack["status"]=="REVIEW_ACKNOWLEDGED" and ack["review"]["requiresSeparateApproval"],ack
        assert ack["review"]["expectedCandidateReceiptSha256"]==reviewed_target["expectedCandidateReceiptSha256"]
        assert not ack["canMaterialize"] and not list(independent.iterdir())
        click_enrollment("checkNotesDetachedCandidate")
        drain_until(lambda:len(replies)==44 and not store.property("recoveryCandidateReviewBusy"))
        assert replies[-1]["data"]["status"]=="NOT_PRESENT"
        assert files(data)==audited_owner and files(good)==audited_destination
        # The *developer fixture only* now creates the exact real detached
        # candidate on disk in the fixed synthetic workspace. Product has
        # no materialization route and only checks its independent bytes.
        import pc_detached_recovery_candidate as fixture
        p=earlier["plan"]
        req={"selection":{"generation":p["generation"],"receiptSha256":p["receiptSha256"],
                          "enrollmentReceiptSha256":p["enrollmentReceiptSha256"],"auditAnchor":p["auditAnchor"]},
             "planSha256":earlier["planSha256"],"target":reviewed_target["target"],
             "targetSha256":reviewed_target["targetSha256"],"expectedCandidateReceiptSha256":reviewed_target["expectedCandidateReceiptSha256"],"confirmed":True}
        made=fixture.materialize(temp,store.property("sourceHash"),req,owner)
        assert made["status"]=="VERIFIED_DETACHED_CANDIDATE",made
        candidate_before=files(independent)
        click_enrollment("checkNotesDetachedCandidate")
        drain_until(lambda:len(replies)==45 and not store.property("recoveryCandidateReviewBusy"))
        inspected=replies[-1]["data"]
        assert inspected["status"]=="VERIFIED_IMPORT_REVIEW",inspected
        assert inspected["candidateReceiptSha256"]==made["candidateReceiptSha256"]
        assert inspected["summary"]["notes"]==1 and inspected["summary"]["assets"]==1
        assert not inspected["canImport"] and not inspected["canRestore"]
        QTest.qWait(100)
        cstatus=window.findChild(QQuickItem,"notesDetachedCandidateStatus")
        assert "VERIFIED IMPORT REVIEW" in cstatus.property("text")
        assert files(independent)==candidate_before and files(data)==audited_owner and files(good)==audited_destination
        picker_choices.append(independent)
        click_enrollment("chooseNotesRecoveryTarget")
        drain_until(lambda:len(replies)==46 and not store.property("recoveryTargetBusy"))
        assert replies[-1]["data"]["status"]=="EXISTING_TARGET"
        assert not store.property("canAcknowledgeCopyReview")
        assert files(independent)==candidate_before
        picker_choices.append(good)
        click_enrollment("chooseNotesRecoveryTarget")
        drain_until(lambda:len(replies)==47 and not store.property("recoveryTargetBusy"))
        assert replies[-1]["data"]["status"]=="HOLD" and not targetpanel.isVisible()
        assert store.property("recoveryTargetUnconfirmed")
        picker_count=len(picker_replies)
        picker_choices.append(None)
        click_enrollment("chooseNotesRecoveryTarget")
        drain_until(lambda:len(picker_replies)==picker_count+1 and not store.property("recoveryTargetBusy"))
        assert len(replies)==47 and not targetpanel.isVisible()
        assert files(data)==audited_owner and files(good)==audited_destination
        enrolled=files(data)
        (good/enrollment.MARKER).write_bytes(b"damaged marker")
        click_enrollment("prepareNotesRecoveryPlan")
        drain_until(lambda:len(replies)==48 and not store.property("recoveryPlanBusy"))
        assert replies[-1]["data"]["status"]=="HOLD" and not planpanel.isVisible()
        assert store.property("recoveryPlanUnconfirmed")
        click_enrollment("previewNotesRecoveryGeneration")
        drain_until(lambda:len(replies)==49 and not store.property("recoveryPreviewBusy"))
        assert replies[-1]["data"]["status"]=="HOLD" and not panel.isVisible()
        assert store.property("recoveryPreviewUnconfirmed")
        click_enrollment("startNotesHistoryAudit")
        drain_until(lambda:len(replies)==50 and not store.property("historyAuditBusy"))
        assert replies[-1]["data"]["status"]=="HOLD" and store.property("historyAuditHold")
        click_enrollment("checkNotesEnrollmentStatus")
        drain_until(lambda:len(replies)==51 and not store.property("enrollmentBusy"))
        assert replies[-1]["data"]["status"]=="HOLD"
        assert not store.property("canConfirmEnrollment") and files(data)==enrolled
    window.close()
    window.deleteLater()
    QTest.qWait(20)

print("Native Notes recovery and capture scope pointer → actual singleton → exact writer CLI → sanitized labels; real asset, damage, stale source, exact PC chooser receipt, no-write enrollment plan preview, refusal/cancel/replacement, exact confirmed marker/receipt and restart HOLD, two confirmed append-only generations with previous/next pointer verification and exact selected recovery preview (historical/current/HOLD), two explicit integrity batches detecting corrupt archived generation and distinct unchecked counts, deterministic audited selected recovery plan, explicit no-write detached target review, inert acknowledgement, actual fixture candidate read-only import review, refusal/cancel and HOLD PASS")
