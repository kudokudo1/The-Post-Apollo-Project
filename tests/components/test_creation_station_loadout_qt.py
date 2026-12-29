#!/usr/bin/env python3
"""Actual Qt appearance provider, explicit pointer capture, same subprocess owner, isolated XDG."""
import json,os,sys,tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,Property,Signal,Slot,QPoint,QPointF,QUrl,Qt,QProcess,QProcessEnvironment
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem
from PySide6.QtTest import QTest
ROOT=Path(__file__).resolve().parents[2]
SCRIPT=ROOT/"scripts/hologram/creation_archive.py"
class Bridge(QObject):
    changed=Signal()
    published=Signal("QVariant","QVariant")
    loadoutOpened=Signal("QVariant")
    def __init__(self,base):
        super().__init__();self.base=base;self._snapshot=None;self._busy=False;self._notice="";self.last=None
    @Property("QVariant",notify=changed)
    def snapshot(self):return self._snapshot
    @Property(bool,notify=changed)
    def busy(self):return self._busy
    @Property(str,notify=changed)
    def notice(self):return self._notice
    @Slot(result=bool)
    def read(self):return self.submit({"operation":"read"})
    @Slot("QVariant",result=bool)
    def save(self,request):return self.submit(request.toVariant() if hasattr(request,"toVariant") else request)
    @Slot("QVariant",result=bool)
    def openLoadout(self,ref):return self.submit({"operation":"open-loadout","ref":ref.toVariant() if hasattr(ref,"toVariant") else ref})
    def submit(self,request):
        if self._busy:return False
        self._busy=True;self._notice="";self.changed.emit()
        p=QProcess(self);p.setProgram(sys.executable);p.setArguments(["-B",str(SCRIPT)])
        env=QProcessEnvironment.systemEnvironment();env.insert("XDG_DATA_HOME",str(self.base));p.setProcessEnvironment(env)
        def started():p.write((json.dumps(request)+"\n").encode());p.closeWriteChannel()
        def finished(*_):
            result=json.loads(bytes(p.readAllStandardOutput()));self.last=result;self._busy=False
            if result["ok"] and "snapshot" in result:self._snapshot=result["snapshot"]
            if not result["ok"]:self._notice=result["reason"]
            self.changed.emit()
            if result["ok"] and request["operation"]=="save-loadout":self.published.emit(result,request)
            if result["ok"] and request["operation"]=="open-loadout":self.loadoutOpened.emit(result["entry"])
            p.deleteLater()
        p.started.connect(started);p.finished.connect(finished);p.start();return True

def wait(bridge):
    for _ in range(250):
        if not bridge.busy:return
        QTest.qWait(20)
    raise AssertionError("owner timeout")
def variant(v):return v.toVariant() if hasattr(v,"toVariant") else v
app=QGuiApplication([])
with tempfile.TemporaryDirectory(prefix="loadout-native-") as temp:
    base=Path(temp)/"data";base.mkdir();store=base/"post-apollo/hologram"
    stub=Path(temp)/"Quickshell";stub.mkdir()
    (stub/"qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\nLazyLoader 1.0 LazyLoader.qml\n")
    (stub/"Stub.qml").write_text("import QtQuick\nItem {}\n")
    (stub/"LazyLoader.qml").write_text("import QtQuick\nLoader { id: deferred; default property alias body: deferred.sourceComponent }\n")
    engine=QQmlApplicationEngine();engine.addImportPath(temp)
    engine.load(QUrl.fromLocalFile(str(ROOT/"tests/components/creation_station_loadout_native_harness.qml")))
    assert engine.rootObjects();window=engine.rootObjects()[0]
    bridge=Bridge(base);window.setProperty("archiveOwner",bridge);bridge.read();wait(bridge);QTest.qWait(100)
    def visual(item,name):
        if item.objectName()==name:return item
        if isinstance(item,QQuickItem):
            for child in item.childItems():
                result=visual(child,name)
                if result is not None:return result
        return None
    def find(item,name):
        r=item.findChild(QObject,name) or visual(item,name);assert r is not None,name;return r
    def click(item):
        p=item.mapToScene(QPointF(item.width()/2,item.height()/2))
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(p.x()),round(p.y())));QTest.qWait(100)
    surface=find(window,"creationStationWidgetFrame")
    click(find(surface,"creationStationMode_saved"));click(find(surface,"creationStationLibraryMode_archive"));click(find(surface,"creationStationArchiveKind_loadouts"))
    pane=find(surface,"creationStationLoadoutPane")
    assert surface.property("selectedLibraryModeId")=="archive"
    assert surface.findChild(QObject,"creationStationLibraryMode_loadout") is None
    assert surface.findChild(QObject,"creationStationArchivePane") is None
    assert window.property("captures")==0 and not store.exists()
    click(find(pane,"creationStationLoadoutRefresh"));wait(bridge)
    assert window.property("captures")==0 and not store.exists()
    name=find(pane,"creationStationLoadoutName");click(name)
    for key in (Qt.Key_L,Qt.Key_O,Qt.Key_A,Qt.Key_D):
        QTest.keyClick(window,key)
    assert name.property("text").lower()=="load"
    click(find(pane,"creationStationLoadoutSave"));wait(bridge);QTest.qWait(100)
    assert bridge.last["ok"],bridge.last
    assert window.property("captures")==1
    doc=bridge.last["document"];assert doc["scope"]=="resolved-shared-appearance-v1"
    actual=next(i for i in doc["widgets"] if i["id"]=="test-actual")["frames"][0]
    assert actual["fill"]["color"]=="#123456" and actual["border"]["color"]=="#654321" and actual["border"]["width"]==3
    assert actual["material"]["base"]=="#112233" and actual["heading"]["font"]["pixelSize"]==16
    assert actual["heading"]["font"]["resolvedFamily"]
    opt=next(i for i in doc["widgets"] if i["id"]=="test-optical")["frames"][0]
    assert opt["optical"]["borderColor"]=="#1122EE" and opt["optical"]["outerStrength"]==1.6
    assert next(i for i in doc["widgets"] if i["id"]=="not-mounted")["status"]=="not-mounted"
    mod=next(i for i in doc["modules"] if i["id"]=="projector")["recipe"]
    assert mod["paint"][0]["border"]=="#A1B2C3"
    assert "PRIVATE TEST HEADING OMITTED" not in json.dumps(doc)
    assert bridge.last["snapshot"]["loadouts"][0]["activeEligible"] is False
    # New subprocess and changed current visual token cannot rewrite saved document.
    find(window,"loadoutLiveFrame").setProperty("borderWidth",5)
    fresh=Bridge(base);window.setProperty("archiveOwner",fresh);fresh.read();wait(fresh);QTest.qWait(100)
    # Existing Archive filters share one visible catalog at a time.
    click(find(surface,"creationStationArchiveKind_colors"))
    assert surface.findChild(QObject,"creationStationLoadoutPane") is None
    assert find(surface,"creationStationArchivePane")
    click(find(surface,"creationStationArchiveKind_loadouts"))
    pane=find(surface,"creationStationLoadoutPane")
    click(find(pane,"creationStationLoadoutEntry_load"));click(find(pane,"creationStationLoadoutOpen"));wait(fresh);QTest.qWait(100)
    assert fresh.last["entry"]["document"]==doc and window.property("captures")==1
    click(find(pane,"creationStationLoadoutSave"));wait(fresh);QTest.qWait(100)
    assert fresh.last["ok"] and fresh.last["published"]["revision"]==2
    assert window.property("captures")==2
    revised=next(i for i in fresh.last["document"]["widgets"] if i["id"]=="test-actual")["frames"][0]
    assert revised["border"]["width"]==5
    state=json.loads((store/"state.json").read_text())
    assert state["format"]==6 and state["activeAppearance"]["id"]=="original-post-apollo" and state["activeAppearance"]["revision"]==0
    assert len(state["profiles"]["authoring-loadout"]["load"])==2
    window.close()
print("PASS: actual Qt running frame/dock override colors, shared tokens, partial inventory, no automatic capture, exact owner Save/restart/Inspect/revision, private title excluded and unchanged activation")
