#!/usr/bin/env python3
"""Native Archive button through actual guarded Hologram subprocess, isolated XDG home."""
import json,os,sys,tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,Property,Signal,Slot,QPoint,QPointF,QProcess,QProcessEnvironment,QUrl,Qt,QCoreApplication,QEvent
from PySide6.QtGui import QGuiApplication,QKeyEvent,QWheelEvent
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem
from shiboken6 import isValid
from PySide6.QtTest import QTest

ROOT=Path(__file__).resolve().parents[2]
SCRIPT=ROOT/"scripts/hologram/creation_archive.py"
sys.path.insert(0,str(SCRIPT.parent))
import profile_store_candidate as owner
import picture_palette_candidate as picture_source
from PIL import Image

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
                if request["operation"] in ("save","save-authoring"):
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
    # Exact live operator observation, but only inside isolated test XDG.
    path.mkdir(parents=True,mode=0o700)
    lock=path/"owner.lock";fd=os.open(lock,os.O_CREAT|os.O_EXCL|os.O_WRONLY,0o600);os.close(fd)
    bridge.read();wait_for(lambda:not bridge.busy,"pending bootstrap read")
    assert bridge.snapshot["userStatus"]=="empty" and bridge.snapshot["archiveReason"]=="BOOTSTRAP_PENDING"
    assert list(path.iterdir())==[lock] and bridge.snapshot["archiveReceipt"] is None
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
    wanted=variant(draft.property("document"))["palette"]
    assert wanted==owner.seed_palette(2)["palette"]
    assert not draft.property("draftDirty") and list(path.iterdir())==[lock]
    click(find(frame,"creationStationMode_saved"));click(find(frame,"creationStationLibraryMode_archive"))
    pane=find(frame,"creationStationArchivePane")
    name=find(pane,"creationStationArchiveName")
    button=find(pane,"creationStationArchiveSave")
    assert not button.property("available")
    def type_name(value):
        for char in value:
            key=Qt.Key_Space if char==" " else Qt.Key_Minus if char=="-" else getattr(Qt.Key,"Key_"+char.upper())
            mods=Qt.ShiftModifier if char.isupper() else Qt.NoModifier
            QCoreApplication.sendEvent(window,QKeyEvent(QEvent.KeyPress,key,mods,char))
            QCoreApplication.sendEvent(window,QKeyEvent(QEvent.KeyRelease,key,mods,char))
        QTest.qWait(50)
    click(name);type_name("Original Post Apollo")
    assert name.property("text")=="Original Post Apollo",repr(name.property("text"))
    assert button.property("available")
    click(button)
    wait_for(lambda:not bridge.busy and len(bridge.observed)==3,"save")
    assert bridge.observed[-1][1]["ok"],bridge.observed[-1]
    assert path.is_dir()
    assert not draft.property("draftDirty") and draft.property("sourceKind")=="user"
    first=owner.run(str(path),{"operation":"state"})
    ref=first["state"]["profiles"]["colors"]["original-post-apollo-2"][-1]
    assert ref["revision"]==1 and owner.run(str(path),{"operation":"open","ref":ref})["document"]["palette"]==wanted
    assert first["state"]["activeAppearance"]==owner.reference("appearance",owner.original_appearance())
    assert find(pane,"creationStationArchiveEntry_original-post-apollo-2").property("label")=="Original Post Apollo // R1"
    assert first["state"]["format"]==3
    assert owner.display_name(first["state"],ref)=="Original Post Apollo"
    # Explicit update from the exact saved current source.
    click(find(frame,"creationStationMode_palette"));assert draft.editHsv(.7,.8,.9)
    click(find(frame,"creationStationMode_saved"))
    pane=find(frame,"creationStationArchivePane")
    button=find(pane,"creationStationArchiveSave")
    assert button.property("available")
    click(button);wait_for(lambda:not bridge.busy and len(bridge.observed)==4,"revision")
    state=owner.run(str(path),{"operation":"state"})["state"]
    assert [r["revision"] for r in state["profiles"]["colors"]["original-post-apollo-2"]]==[1,2]
    assert state["activeAppearance"]==first["state"]["activeAppearance"]
    # Exact custom authoring palette, separate identity and owner domain.
    click(find(frame,"creationStationMode_palette"));extra=draft.addSwatch()
    assert draft.editHsv(.2,.5,.6)
    authoring=variant(draft.authoringDocument())
    click(find(frame,"creationStationMode_saved"))
    pane=find(frame,"creationStationArchivePane")
    name=find(pane,"creationStationArchiveName");button=find(pane,"creationStationArchiveSave")
    assert not button.property("available")
    click(name)
    type_name("Custom Set");assert button.property("available")
    click(button);wait_for(lambda:not bridge.busy and len(bridge.observed)==5,"authoring save")
    assert bridge.observed[-1][1]["ok"],bridge.observed[-1]
    ref=variant(draft.property("authoringRef"));assert ref["domain"]=="authoring-colors"
    assert not draft.property("draftDirty")
    saved=owner.run(str(path),{"operation":"open","ref":ref})["document"]
    assert saved["swatches"]==authoring["swatches"] and saved["source"]==authoring["source"]
    assert saved["semanticDraft"]==authoring["semanticDraft"] and saved["nextCustomSwatch"]==authoring["nextCustomSwatch"]
    state=owner.run(str(path),{"operation":"state"})["state"]
    assert state["format"]==3 and state["activeAppearance"]==first["state"]["activeAppearance"]
    assert find(pane,"creationStationArchiveEntry_custom-set").property("label")=="Custom Set // R1 // EDIT"
    assert find(pane,"creationStationArchiveEntry_original-post-apollo-2").property("label")=="Original Post Apollo // R2"
    # Separate bridge process and Palette catalog reload, exact data and monotonic IDs.
    fresh=Bridge(base);fresh.submit({"operation":"read"})
    wait_for(lambda:not fresh.busy,"restart read")
    stored=next(entry for entry in fresh.snapshot["user"] if entry["id"]=="custom-set")
    assert stored["ref"]==ref and not stored["activeEligible"]
    window.setProperty("archiveOwner",fresh);QTest.qWait(100)
    click(find(frame,"creationStationMode_palette"))
    assert draft.selectCatalogEntry("original")
    def open_catalog(key):
        listing=find(frame,"creationStationCatalogList")
        entries=variant(draft.property("catalogEntries"))
        index=next(i for i,e in enumerate(entries) if e["key"]==key)
        # The catalog's delayed reveal of the original selection must settle
        # before a real wheel gesture scrolls to a clipped saved entry.
        QTest.qWait(100)
        for attempt in range(20):
            row=visual_find(listing,"creationStationCatalogEntry_"+key)
            top=listing.mapToScene(QPointF(0,0)).y()
            if row is not None and top<=row.mapToScene(QPointF(0,0)).y()<=top+listing.height()-row.height():
                break
            p=listing.mapToScene(QPointF(listing.width()/2,12))
            direction=-120 if index>0 and (row is None or row.mapToScene(QPointF(0,0)).y()>top) else 120
            QGuiApplication.sendEvent(window,QWheelEvent(p,p,QPoint(),QPoint(0,direction),Qt.NoButton,Qt.NoModifier,Qt.ScrollUpdate,False))
            QTest.qWait(100)
        else:raise AssertionError(("catalog row not visible after real wheel",key))
        click(row)
        assert draft.property("catalogTargetKey")==key
        click(find(frame,"creationStationPaletteCatalogLoad"))
        assert draft.property("selectedCatalogKey")==key
    open_catalog("user:custom-set")
    assert variant(draft.property("customSwatches"))==saved["swatches"]
    assert variant(draft.property("authoringRef"))==ref
    assert draft.property("nextCustomSwatch")==saved["nextCustomSwatch"]
    assert not draft.property("draftDirty")
    # Explicit override of the currently opened authoring identity.
    assert draft.selectRole(extra);assert draft.editHsv(.3,.6,.7)
    click(find(frame,"creationStationMode_saved"));pane=find(frame,"creationStationArchivePane")
    assert pane.property("presetName")=="Custom Set"
    click(find(pane,"creationStationArchiveSave"))
    wait_for(lambda:not fresh.busy and len(fresh.observed)==2,"authoring override")
    assert fresh.observed[-1][1]["ok"],fresh.observed[-1]
    assert variant(draft.property("authoringRef"))["revision"]==2
    assert not draft.property("draftDirty")
    # Bundled source palette: exact labels, colors, source digests and license.
    click(find(frame,"creationStationMode_palette"))
    assert draft.selectCatalogEntry("bundled:dracula-oss")
    assert draft.selectRole("source-0");assert draft.editHsv(.25,.75,.5)
    expected_raw=variant(draft.authoringDocument())
    click(find(frame,"creationStationMode_saved"));pane=find(frame,"creationStationArchivePane")
    name=find(pane,"creationStationArchiveName");click(name)
    type_name("Raw Set");click(find(pane,"creationStationArchiveSave"))
    wait_for(lambda:not fresh.busy and len(fresh.observed)==3,"bundled save")
    assert fresh.observed[-1][1]["ok"],fresh.observed[-1]
    assert not draft.property("draftDirty")
    click(find(frame,"creationStationMode_palette"))
    assert draft.selectCatalogEntry("original")
    open_catalog("user:raw-set")
    assert variant(draft.property("customSwatches"))==expected_raw["swatches"]
    assert variant(draft.property("sourceReceipt"))==expected_raw["source"]["receipt"]
    assert draft.property("sourceKind")=="bundled"
    # Picture receipt uses digest and dimensions only, no image path or bytes.
    assert draft.selectCatalogEntry("original")
    image=Path(temp)/"disposable-picture.png"
    Image.new("RGB",(10,10),"#123456").save(image)
    picture=picture_source.preview_file(str(image))
    assert window.importArchivePicture(json.dumps(picture))
    expected_picture=variant(draft.authoringDocument())
    click(find(frame,"creationStationMode_saved"));pane=find(frame,"creationStationArchivePane")
    name=find(pane,"creationStationArchiveName");click(name)
    type_name("Picture Set");click(find(pane,"creationStationArchiveSave"))
    wait_for(lambda:not fresh.busy and len(fresh.observed)==4,"picture save")
    assert fresh.observed[-1][1]["ok"],fresh.observed[-1]
    click(find(frame,"creationStationMode_palette"))
    assert draft.selectCatalogEntry("original")
    open_catalog("user:picture-set")
    assert variant(draft.property("customSwatches"))==expected_picture["swatches"]
    assert variant(draft.property("sourceReceipt"))==expected_picture["source"]["receipt"]
    assert draft.property("sourceKind")=="picture"
    assert picture["source"]["imageSha256"]==__import__("hashlib").sha256(image.read_bytes()).hexdigest()
    assert all(str(image).encode() not in p.read_bytes() for p in path.rglob("*.json"))
    assert owner.run(str(path),{"operation":"state"})["state"]["activeAppearance"]==first["state"]["activeAppearance"]
    # Real New catalog row is session-only until explicit native Archive Save.
    before=(path/"state.json").read_bytes()
    click(find(frame,"creationStationPaletteCatalogNew"))
    assert draft.property("hasSessionCatalogDraft") and draft.property("catalogTargetKey")=="draft:new-palette"
    assert find(frame,"creationStationCatalogEntry_draft:new-palette").property("selected")
    assert (path/"state.json").read_bytes()==before
    assert draft.selectRole("red") and draft.editHsv(.18,.7,.68)
    expected=variant(draft.property("document"))["palette"]
    click(find(frame,"creationStationMode_saved"));pane=find(frame,"creationStationArchivePane")
    assert pane.property("presetName")=="New Palette"
    click(find(pane,"creationStationArchiveSave"));wait_for(lambda:not fresh.busy and len(fresh.observed)==5,"new visible draft save")
    assert fresh.observed[-1][1]["ok"],fresh.observed[-1]
    assert not draft.property("hasSessionCatalogDraft") and draft.property("selectedCatalogKey")=="user:new-palette"
    click(find(frame,"creationStationMode_palette"));QTest.qWait(70)
    assert find(frame,"creationStationCatalogEntry_user:new-palette").property("selected")
    assert all(row["kind"]!="draft" for row in variant(draft.property("catalogEntries")))
    new_ref=fresh.observed[-1][1]["published"]
    assert owner.run(str(path),{"operation":"open","ref":new_ref})["document"]["palette"]==expected
    click(find(frame,"creationStationPaletteCatalogNew"));assert draft.property("hasSessionCatalogDraft")
    click(find(frame,"creationStationPaletteCatalogDiscard"));assert not draft.property("hasSessionCatalogDraft")
    assert draft.property("selectedCatalogKey")=="user:new-palette"
    assert find(frame,"creationStationCatalogEntry_user:new-palette").property("selected")
    window.close()
print("PASS: native mixed-case human names and unchanged Original SD Save click, real isolated guarded palette revision owner, exact restart readback/list, lossless custom/bundled/picture roundtrip, exact authoring override, immutable active appearance")
