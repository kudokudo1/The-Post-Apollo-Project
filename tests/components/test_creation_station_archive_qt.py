#!/usr/bin/env python3
"""Native Archive button through actual guarded Hologram subprocess, isolated XDG home."""
import json,os,sys,tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,Property,Signal,Slot,QPoint,QPointF,QProcess,QProcessEnvironment,QUrl,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem
from shiboken6 import isValid
from PySide6.QtTest import QTest

ROOT=Path(__file__).resolve().parents[2]
SCRIPT=ROOT/"scripts/hologram/creation_archive.py"
sys.path.insert(0,str(SCRIPT.parent))
import profile_store_candidate as owner

class Bridge(QObject):
    changed=Signal()
    published=Signal("QVariant","QVariant")
    def __init__(self,base):
        super().__init__()
        self.base=base; self._snapshot=None;self._busy=False;self._notice=""
        self.observed=[]
    @Property("QVariant",notify=changed)
    def snapshot(self):return self._snapshot
    @Property(bool,notify=changed)
    def busy(self):return self._busy
    @Property(str,notify=changed)
    def notice(self):return self._notice
    @Slot("QVariant",result=bool)
    def save(self,request):
        return self.submit(request.toVariant() if hasattr(request,"toVariant") else request)
    @Slot(result=bool)
    def read(self):return self.submit({"operation":"read"})
    def submit(self,request):
        if self._busy:return False
        self._busy=True;self._notice="";self.changed.emit()
        process=QProcess(self)
        process.setProgram(sys.executable)
        process.setArguments(["-B",str(SCRIPT)])
        env=QProcessEnvironment.systemEnvironment()
        env.insert("XDG_DATA_HOME",str(self.base))
        process.setProcessEnvironment(env)
        def started():
            process.write((json.dumps(request)+"\n").encode())
            process.closeWriteChannel()
        def finish(*_):
            result=json.loads(bytes(process.readAllStandardOutput()))
            self.observed.append((request,result))
            self._busy=False
            if result["ok"]:
                self._snapshot=result["snapshot"]
                if request["operation"]=="save":
                    self._notice="SAVED"
                    self.changed.emit()
                    self.published.emit(result,request)
            else:self._notice=result["reason"]
            self.changed.emit();process.deleteLater()
        process.started.connect(started);process.finished.connect(finish)
        process.start();return True

def wait_for(fn,reason):
    for _ in range(200):
        if fn():return
        QTest.qWait(25)
    raise AssertionError(reason)

def variant(value):
    return value.toVariant() if hasattr(value,"toVariant") else value
def visual_find(root,name):
    if root.objectName()==name:return root
    if isinstance(root,QQuickItem):
        for child in root.childItems():
            found=visual_find(child,name)
            if found is not None:return found
    return None
def find(root,name):
    item=root.findChild(QObject,name)
    if item is None or not isValid(item):item=visual_find(root,name)
    assert item is not None,name
    return item

app=QGuiApplication([])
with tempfile.TemporaryDirectory(prefix="creation-archive-") as temp:
    base=Path(temp)/"data";base.mkdir()
    path=base/"post-apollo"/"hologram"
    stub=Path(temp)/"Quickshell";stub.mkdir()
    (stub/"qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\nLazyLoader 1.0 LazyLoader.qml\n")
    (stub/"Stub.qml").write_text("import QtQuick\nItem {}\n")
    (stub/"LazyLoader.qml").write_text("import QtQuick\nLoader { id: deferred; default property alias body: deferred.sourceComponent }\n")
    bridge=Bridge(base);bridge.submit({"operation":"read"})
    wait_for(lambda:not bridge.busy,"read")
    assert bridge.snapshot["userStatus"]=="empty" and not path.exists()
    engine=QQmlApplicationEngine();engine.addImportPath(temp)
    engine.load(QUrl.fromLocalFile(str(ROOT/"tests/components/creation_station_mode_rail_native_harness.qml")))
    assert engine.rootObjects()
    window=engine.rootObjects()[0];window.resize(1340,600)
    window.setProperty("workshopHeight",400)
    window.setProperty("archiveOwner",bridge)
    QTest.qWait(100)
    def click(item):
        p=item.mapToScene(QPointF(item.width()/2,item.height()/2))
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(p.x()),round(p.y())))
        QTest.qWait(70)
    frame=find(window,"creationStationWidgetFrame")
    click(find(window,"postApolloCreationStationButton"))
    QTest.qWait(250)
    draft=find(frame,"creationStationPaletteDraft")
    # Native edit seam exercised by palette tests, here focus the actual SD save.
    assert draft.selectRole("blue")
    assert draft.editHsv(.5,.9,.8)
    wanted=variant(draft.property("document"))["palette"]
    assert draft.property("draftDirty") and not path.exists()
    click(find(frame,"creationStationMode_saved"));click(find(frame,"creationStationLibraryMode_archive"))
    pane=find(frame,"creationStationArchivePane")
    name=find(pane,"creationStationArchiveName")
    button=find(pane,"creationStationArchiveSave")
    assert not button.property("available")
    click(name)
    for char in "test-palette": QTest.keyClick(window,Qt.Key_Minus if char=="-" else getattr(Qt.Key,"Key_"+char.upper()))
    QTest.qWait(50)
    assert button.property("available")
    click(button)
    wait_for(lambda:not bridge.busy and len(bridge.observed)==2,"save")
    assert bridge.observed[-1][1]["ok"],bridge.observed[-1]
    assert path.is_dir()
    assert not draft.property("draftDirty") and draft.property("sourceKind")=="user"
    first=owner.run(str(path),{"operation":"state"})
    ref=first["state"]["profiles"]["colors"]["test-palette"][-1]
    assert ref["revision"]==1 and owner.run(str(path),{"operation":"open","ref":ref})["document"]["palette"]==wanted
    assert first["state"]["activeAppearance"]==owner.reference("appearance",owner.original_appearance())
    assert find(pane,"creationStationArchiveEntry_test-palette")
    # Explicit update from the exact saved current source.
    click(find(frame,"creationStationMode_palette"));assert draft.editHsv(.7,.8,.9)
    click(find(frame,"creationStationMode_saved"))
    pane=find(frame,"creationStationArchivePane")
    button=find(pane,"creationStationArchiveSave")
    assert button.property("available")
    click(button);wait_for(lambda:not bridge.busy and len(bridge.observed)==3,"revision")
    state=owner.run(str(path),{"operation":"state"})["state"]
    assert [r["revision"] for r in state["profiles"]["colors"]["test-palette"]]==[1,2]
    assert state["activeAppearance"]==first["state"]["activeAppearance"]
    # Unsupported authoring swatches are visible but never silently dropped.
    click(find(frame,"creationStationMode_palette"));draft.addSwatch()
    click(find(frame,"creationStationMode_saved"))
    pane=find(frame,"creationStationArchivePane")
    assert not find(pane,"creationStationArchiveSave").property("available")
    assert "RAW/CUSTOM" in pane.property("status")
    assert len(bridge.observed)==3
    # Independent process and new bridge recover exact durable user entry.
    fresh=Bridge(base);fresh.submit({"operation":"read"})
    wait_for(lambda:not fresh.busy,"restart read")
    assert fresh.snapshot["userStatus"]=="ready" and fresh.snapshot["user"][0]["ref"]["revision"]==2
    window.setProperty("archiveOwner",fresh);QTest.qWait(100)
    assert find(pane,"creationStationArchiveEntry_test-palette")
    assert owner.run(str(path),{"operation":"state"})["state"]==state
    window.close()
print("PASS: native SD Save click, real isolated guarded palette revision owner, exact restart readback/list, canonical-only refusal and immutable active appearance")
