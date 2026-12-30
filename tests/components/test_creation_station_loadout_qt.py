#!/usr/bin/env python3
"""Actual Qt appearance provider, explicit pointer capture, same subprocess owner, isolated XDG."""
import json,os,sys,tempfile,subprocess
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
    consumerPreviewed=Signal("QVariant","QVariant")
    def __init__(self,base,script=SCRIPT):
        super().__init__();self.base=base;self._snapshot=None;self._busy=False;self._notice="";self.last=None;self.script=script;self.deferConsumer=False;self.delayedConsumer=None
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
    @Slot("QVariant",str,result=bool)
    def previewConsumer(self,ref,target):
        return self.submit({"operation":"preview-consumer","ref":ref.toVariant() if hasattr(ref,"toVariant") else ref,"targetFamily":target})
    def submit(self,request):
        if self._busy:return False
        self._busy=True;self._notice="";self.changed.emit()
        p=QProcess(self);p.setProgram(sys.executable);p.setArguments(["-B",str(self.script)])
        env=QProcessEnvironment.systemEnvironment();env.insert("XDG_DATA_HOME",str(self.base));p.setProcessEnvironment(env)
        def started():p.write((json.dumps(request)+"\n").encode());p.closeWriteChannel()
        def finished(*_):
            result=json.loads(bytes(p.readAllStandardOutput()));self.last=result;self._busy=False
            if result["ok"] and "snapshot" in result:self._snapshot=result["snapshot"]
            if not result["ok"]:self._notice=result["reason"]
            self.changed.emit()
            if result["ok"] and request["operation"] in ("save-loadout","save-loadout-edit","save-loadout-starter"):self.published.emit(result,request)
            if result["ok"] and request["operation"]=="open-loadout":self.loadoutOpened.emit(result["entry"])
            if result["ok"] and request["operation"]=="preview-consumer":
                if self.deferConsumer:self.delayedConsumer=(result["preview"],request)
                else:self.consumerPreviewed.emit(result["preview"],request)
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
    # REAL Loadouts pane -> single existing owner subprocess -> receipt, then
    # explicit native clipboard. No palette capture, archive initialization,
    # profile/theme activation or external process is executed by preview.
    factory_entry=bridge.snapshot["factoryLoadouts"][0]
    click(find(pane,"creationStationLoadoutEntry_"+factory_entry["id"]))
    click(find(pane,"creationStationLoadoutConsumers"))
    consumer=find(pane,"creationStationConsumerPreviewPane")
    for target in ("lunar-landing","pretty-kitty","zellij","btop","gtk3-light","gtk3-dark","gtk4"):
        click(find(consumer,"creationStationConsumerTarget_"+target))
        assert not find(consumer,"creationStationConsumerCopyArtifact").property("enabled")
        click(find(consumer,"creationStationConsumerPreview"));wait(bridge);QTest.qWait(80)
        receipt=bridge.last["preview"]
        assert receipt["sourceRef"]==factory_entry["ref"] and receipt["targetFamily"]==target
        assert not receipt["canApply"] and not receipt["activeEligible"]
        assert consumer.property("receiptCurrent"),(target,variant(consumer.property("pending")),variant(consumer.property("receipt")),variant(consumer.property("sourceRef")))
        app.clipboard().setText("sentinel")
        click(find(consumer,"creationStationConsumerCopyArtifact"))
        assert app.clipboard().text()==receipt["artifacts"][0]["text"]
        click(find(consumer,"creationStationConsumerCopyReceipt"))
        assert json.loads(app.clipboard().text())==receipt
        assert not store.exists() and window.property("captures")==0
    # Late response after switching a target cannot re-enable either Copy.
    bridge.deferConsumer=True
    click(find(consumer,"creationStationConsumerTarget_lunar-landing"))
    click(find(consumer,"creationStationConsumerPreview"));wait(bridge)
    assert bridge.delayedConsumer is not None
    click(find(consumer,"creationStationConsumerTarget_btop"))
    bridge.consumerPreviewed.emit(*bridge.delayedConsumer);QTest.qWait(80)
    assert not consumer.property("receiptCurrent")
    assert not find(consumer,"creationStationConsumerCopyArtifact").property("enabled")
    assert not find(consumer,"creationStationConsumerCopyReceipt").property("enabled")
    bridge.deferConsumer=False
    click(find(pane,"creationStationLoadoutConsumers"))
    click(find(pane,"creationStationLoadoutNewCapture"))
    print("PASS: actual Loadouts seven shared consumer targets, exact artifact + receipt clipboard, stale response refusal and no archive/capture writes")
    name=find(pane,"creationStationLoadoutName");click(name)
    for key in (Qt.Key_L,Qt.Key_O,Qt.Key_A,Qt.Key_D):
        QTest.keyClick(window,key)
    assert name.property("text").lower()=="load"
    click(find(pane,"creationStationLoadoutSave"));wait(bridge);QTest.qWait(100)
    assert bridge.last["ok"],bridge.last
    assert window.property("captures")==1
    doc=bridge.last["document"];assert doc["scope"]=="resolved-shared-appearance-v1"
    actual=next(i for i in doc["widgets"] if i["id"]=="camera")["frames"][0]
    assert actual["fill"]["color"]=="#123456" and actual["border"]["color"]=="#654321" and actual["border"]["width"]==3
    assert actual["material"]["base"]=="#112233" and actual["heading"]["font"]["pixelSize"]==16
    assert actual["heading"]["font"]["resolvedFamily"]
    opt=next(i for i in doc["widgets"] if i["id"]=="projector")["frames"][0]
    assert opt["optical"]["borderColor"]=="#1122EE" and opt["optical"]["outerStrength"]==1.6
    assert next(i for i in doc["widgets"] if i["id"]=="weather")["status"]=="not-mounted"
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
    revised=next(i for i in fresh.last["document"]["widgets"] if i["id"]=="camera")["frames"][0]
    assert revised["border"]["width"]==5
    state=json.loads((store/"state.json").read_text())
    assert state["format"]==6 and state["activeAppearance"]["id"]=="original-post-apollo" and state["activeAppearance"]["revision"]==0
    assert len(state["profiles"]["authoring-loadout"]["load"])==2
    # The saved current capture becomes the actual shared editor draft,
    # not a recapture of the runtime. Original immutable receipts remain.
    source=fresh.last["published"];source_doc=fresh.last["document"]
    click(find(pane,"creationStationLoadoutEntry_load"));click(find(pane,"creationStationLoadoutEdit"));wait(fresh);QTest.qWait(150)
    assert surface.property("loadoutActive"),surface.property("loadoutNotice")
    assert surface.property("selectedModeId")=="palette"
    palette=find(surface,"creationStationPaletteDraft")
    assert variant(palette.property("document"))["palette"]==source_doc["palette"]
    assert not surface.property("loadoutDirty")
    click(find(surface,"creationStationSwatch_blue"))
    before=palette.property("selectedHex");assert palette.editHsv(.11,.9,.8)
    assert palette.property("selectedHex")!=before and surface.property("loadoutDirty")
    color=palette.property("selectedHex")
    assert surface.selectWorkshopMode("surface");QTest.qWait(100)
    assert find(surface,"creationStationLoadoutWorkspace")
    assert surface.selectWorkshopMode("saved");QTest.qWait(100)
    pane=find(surface,"creationStationLoadoutPane")
    assert surface.property("loadoutTarget") is not None
    for _ in range(10):
        target=variant(surface.property("loadoutTarget"))
        if target["widgetId"]=="camera":break
        click(find(pane,"creationStationLoadoutTarget"))
    assert target["widgetId"]=="camera"
    # Actual captured frame, not a synthetic preview, follows the selected
    # target. Mouse interaction reaches the same shared SelectorSlider.
    click(find(surface,"creationStationMode_surface"))
    preview=find(surface,"creationStationLoadoutActualFramePreview")
    assert preview.property("borderWidth")==5 and preview.property("fillColor").name()=="#123456"
    width=find(surface,"creationStationLoadoutFrame_border_width")
    before=window.grabWindow().copy()
    click(width);QTest.qWait(100)
    new_width=preview.property("borderWidth")
    assert new_width!=5,(new_width,width.property("currentValue"))
    assert before!=window.grabWindow()
    # Actual module state, texture and FX captured receipts remain navigable.
    click(find(surface,"creationStationMode_actions"))
    assert "CAPTURED PROJECTOR-FAMILY DOCK" in find(surface,"creationStationLoadoutModeReceipt").property("text")
    click(find(surface,"creationStationMode_textures"))
    click(find(surface,"creationStationLoadoutMode_effects"))
    assert "SHARED EFFECTS" in find(surface,"creationStationLoadoutModeReceipt").property("text")
    close=find(surface,"creationStationLoadoutFrame_halo_closeOpacity")
    prior=variant(surface.property("loadoutTargetFrame"))["halo"]["closeOpacity"]
    pos=close.mapToScene(QPointF(close.width()*.82,close.height()/2))
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(pos.x()),round(pos.y())));QTest.qWait(100)
    glow=variant(surface.property("loadoutTargetFrame"))["halo"]["closeOpacity"]
    assert glow!=prior,(prior,glow,close.property("currentValue"),close.width(),pos)
    click(find(surface,"creationStationLoadoutMode_textures"))
    assert "CAPTURED SHARED MATERIALS" in find(surface,"creationStationLoadoutModeReceipt").property("text")
    click(find(surface,"creationStationLoadoutMode_icons"))
    assert "artwork asset bytes" in find(surface,"creationStationLoadoutModeReceipt").property("text")
    click(find(surface,"creationStationMode_saved"))
    pane=find(surface,"creationStationLoadoutPane")
    click(find(pane,"creationStationLoadoutFonts"))
    font=find(surface,"creationStationFontDraft")
    sample=find(surface,"creationStationFontSample")
    assert font.property("size")==16 and font.property("headingOnly")
    assert sample.property("font").pixelSize()==16
    assert font.setNumber("size",21)
    assert sample.property("font").pixelSize()==21
    assert surface.selectWorkshopMode("saved")
    pane=find(surface,"creationStationLoadoutPane")
    click(find(pane,"creationStationLoadoutSave"));wait(fresh);QTest.qWait(150)
    assert fresh.last["ok"],fresh.last
    derived=fresh.last["document"];assert derived["version"]==2 and derived["derivedFrom"]==source
    assert fresh.last["published"]["revision"]==3
    assert derived["palette"]["blue"]==color and derived["shared"]==source_doc["shared"]
    assert derived["modules"]==source_doc["modules"] and derived["omissions"]==source_doc["omissions"]
    edited=next(w for w in derived["widgets"] if w["id"]=="camera")["frames"][0]
    assert edited["heading"]["font"]["pixelSize"]==21
    assert edited["border"]["width"]==new_width and edited["halo"]["closeOpacity"]==glow
    assert len(fresh.last["snapshot"]["loadouts"])==1
    assert next(w for w in derived["widgets"] if w["id"]=="projector")==next(w for w in source_doc["widgets"] if w["id"]=="projector")
    assert window.property("captures")==2 and not surface.property("loadoutDirty"),surface.property("loadoutNotice")
    assert find(window,"loadoutLiveFrame").property("borderWidth")==5
    # Explicit close and reopen from a fresh subprocess verifies version 2.
    click(find(pane,"creationStationLoadoutEdit"));assert not surface.property("loadoutActive")
    restart=Bridge(base);window.setProperty("archiveOwner",restart);restart.read();wait(restart);QTest.qWait(100)
    click(find(pane,"creationStationLoadoutEntry_load"));click(find(pane,"creationStationLoadoutEdit"));wait(restart);QTest.qWait(100)
    assert surface.property("loadoutActive") and variant(palette.property("document"))["palette"]["blue"]==color
    assert surface.selectWorkshopMode("saved")
    pane=find(surface,"creationStationLoadoutPane")
    for _ in range(10):
        target=variant(surface.property("loadoutTarget"))
        if target["widgetId"]=="camera":break
        click(find(pane,"creationStationLoadoutTarget"))
    assert target["widgetId"]=="camera"
    assert find(surface,"creationStationFontDraft").property("size")==21
    assert not surface.property("loadoutDirty")
    # Save As retains durable source lineage without overwriting or recapturing.
    old=restart.last["entry"]["ref"]
    field=find(pane,"creationStationLoadoutName");click(field)
    QTest.keyClick(window,Qt.Key_A,Qt.ControlModifier)
    for key in (Qt.Key_C,Qt.Key_O,Qt.Key_P,Qt.Key_Y):QTest.keyClick(window,key)
    assert field.property("text").lower()=="copy"
    click(find(pane,"creationStationLoadoutSave"));wait(restart);QTest.qWait(100)
    assert restart.last["ok"],restart.last
    copy=restart.last["document"]
    assert len(restart.last["snapshot"]["loadouts"])==2
    assert copy["id"]=="copy" and copy["revision"]==1 and copy["derivedFrom"]==old
    env=dict(os.environ,XDG_DATA_HOME=str(base))
    def archive(request):
        return json.loads(subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(request)+"\n",text=True,env=env,capture_output=True).stdout)
    snapshot=archive({"operation":"read"})["snapshot"]
    stale=archive({"operation":"save-loadout-edit","displayName":"Stale","sourceRef":source,
        "edit":{"palette":source_doc["palette"],"headings":[]},"expected":snapshot["archiveReceipt"]})
    assert stale=={"ok":False,"reason":"STALE_SOURCE"},stale
    invalid=archive({"operation":"save-loadout-edit","displayName":"Invalid","sourceRef":copy and restart.last["published"],
        "edit":{"palette":source_doc["palette"],"headings":[{"widgetId":"weather","frameIndex":0,"font":{},"color":"#FFFFFF"}]},
        "expected":snapshot["archiveReceipt"]})
    assert invalid=={"ok":False,"reason":"INVALID_LOADOUT_TARGET"},invalid
    sys.path.insert(0,str(SCRIPT.parent))
    import profile_store_candidate as owner_api
    assert owner_api.run(str(store),{"operation":"open","ref":source})["document"]==source_doc
    assert owner_api.run(str(store),{"operation":"open","ref":old})["document"]==derived
    assert window.property("captures")==2
    # Protected factory shared default is available before any user store.
    pane=find(surface,"creationStationLoadoutPane");click(find(pane,"creationStationLoadoutEdit"))
    factory_base=Path(temp)/"factory";factory_base.mkdir()
    factory=Bridge(factory_base);window.setProperty("archiveOwner",factory);factory.read();wait(factory);QTest.qWait(100)
    assert factory.snapshot["userStatus"]=="empty" and any(row["id"]=="original-post-apollo-loadout" for row in factory.snapshot["factoryLoadouts"])
    assert not (factory_base/"post-apollo").exists()
    click(find(pane,"creationStationLoadoutEntry_original-post-apollo-loadout"));click(find(pane,"creationStationLoadoutEdit"));wait(factory);QTest.qWait(100)
    assert surface.property("factoryLoadout"),surface.property("loadoutNotice")
    assert not (factory_base/"post-apollo").exists()
    root_ref=factory.last["entry"]["ref"];root_doc=factory.last["entry"]["document"]
    assert root_ref["revision"]==0 and root_doc["scope"]=="shipped-shared-widget-look-v1"
    assert surface.selectWorkshopMode("surface");QTest.qWait(100)
    canvas=find(surface,"creationStationCanvasDraft")
    assert canvas.property("cornerRadius")==0 and canvas.setRadius(14)
    assert find(surface,"creationStationCanvasLookSpecimen").property("radius")>0
    assert surface.selectWorkshopMode("saved");QTest.qWait(100)
    pane=find(surface,"creationStationLoadoutPane")
    assert find(pane,"creationStationLoadoutName").property("text")=="Original Post Apollo Copy"
    click(find(pane,"creationStationLoadoutSave"));wait(factory);QTest.qWait(120)
    assert factory.last["ok"],factory.last
    variation=factory.last["document"];variation_ref=factory.last["published"]
    assert variation["sharedLook"]["sections"]["canvas"]["radius"]==14 and variation["derivedFrom"]==root_ref
    assert variation_ref["revision"]==1 and len(factory.snapshot["loadouts"])==1
    assert next(row for row in factory.snapshot["factoryLoadouts"] if row["id"]=="original-post-apollo-loadout")["ref"]==root_ref
    assert not surface.property("loadoutDirty"),surface.property("loadoutNotice")
    assert surface.selectWorkshopMode("surface");QTest.qWait(100)
    assert canvas.setRadius(18)
    assert surface.selectWorkshopMode("saved");QTest.qWait(100)
    pane=find(surface,"creationStationLoadoutPane")
    click(find(pane,"creationStationLoadoutSave"));wait(factory);QTest.qWait(100)
    assert factory.last["ok"] and factory.last["published"]["revision"]==2 and len(factory.snapshot["loadouts"])==1
    assert factory.last["document"]["derivedFrom"]==variation_ref
    assert owner_api.loadout_contract.factory_document(owner_api)==root_doc
    final_ref=factory.last["published"];final_doc=factory.last["document"]
    factory_store=factory_base/"post-apollo/hologram"
    raw=(factory_store/"state.json").read_bytes()
    exported=json.loads(subprocess.check_output([sys.executable,"-B",str(SCRIPT.parent/"export_loadout_factory_candidate.py"),
        "--store",str(factory_store),"--ref",json.dumps(final_ref)],text=True))
    assert exported["sourceRef"]==final_ref and exported["sourceDocument"]==final_doc and exported["reviewRequired"]
    assert (factory_store/"state.json").read_bytes()==raw
    click(find(pane,"creationStationLoadoutEdit"));assert not surface.property("loadoutActive")
    factory_fresh=Bridge(factory_base);window.setProperty("archiveOwner",factory_fresh);factory_fresh.read();wait(factory_fresh);QTest.qWait(100)
    click(find(pane,"creationStationLoadoutEntry_original-post-apollo-copy"));click(find(pane,"creationStationLoadoutEdit"));wait(factory_fresh);QTest.qWait(100)
    assert surface.property("factoryLoadout") and canvas.property("cornerRadius")==18
    assert not surface.property("loadoutDirty") and window.property("captures")==2
    # Actual synthetic native appearance -> exact authorized export -> reviewed
    # rich package -> staged bundled catalog -> same editor -> user draft/restart.
    assert surface.selectWorkshopMode("saved");QTest.qWait(100)
    pane=find(surface,"creationStationLoadoutPane");click(find(pane,"creationStationLoadoutEdit"))
    import export_loadout_factory_candidate as exporter
    import bundled_loadout_contract as bundle
    from unittest.mock import patch
    exported_capture=exporter.export(str(store),source)
    assert exported_capture["sourceDocument"]==source_doc
    assert set(w["id"] for w in source_doc["widgets"])=={"camera","projector","weather","creation-station"}
    names=bundle.fonts_in(source_doc)
    approved=bundle.prepare(exported_capture,"factory-loadout-native","Native Reviewed",1,names,True,owner_api)
    for wrong in ([],names+["Unreviewed"]):
        if wrong==names:continue
        try:bundle.prepare(exported_capture,"factory-loadout-native","Native Reviewed",1,wrong,True,owner_api)
        except owner_api.Rejected as exc:assert str(exc)=="PORTABLE_FONT_REVIEW_REQUIRED"
        else:raise AssertionError("unreviewed fonts accepted")
    try:bundle.prepare(exported_capture,"factory-loadout-native","Native Reviewed",1,names,False,owner_api)
    except owner_api.Rejected as exc:assert str(exc)=="PUBLIC_APPEARANCE_REVIEW_REQUIRED"
    else:raise AssertionError("review not required")
    staged=Path(temp)/"bundled";staged.mkdir()
    filename="factory-loadout-native-r1.json";payload=owner_api.encode(approved)
    (staged/filename).write_bytes(payload)
    manifest={"version":1,"defaultId":"factory-loadout-native","entries":[{"id":"factory-loadout-native","revision":1,
        "file":filename,"sha256":owner_api.digest(payload)}]}
    (staged/"catalog-v1.json").write_bytes(owner_api.encode(manifest))
    with patch.object(bundle,"CATALOG",staged):
        row=bundle.entries(owner_api)[0];assert row["default"] and row["ref"]["version"]==4
        bundled=bundle.resolve(row["ref"],owner_api)["document"]
        assert bundled["bundledSource"]["sourceRef"]==source
        assert bundled["widgets"]==source_doc["widgets"] and bundled["modules"]==source_doc["modules"]
        assert bundled["shared"]==source_doc["shared"] and bundled["omissions"]==source_doc["omissions"]
        # A different exact factory revision is retained, not overwritten.
        approved2=bundle.prepare(exporter.export(str(store),old),"factory-loadout-native","Native Reviewed",2,
            bundle.fonts_in(derived),True,owner_api)
        data2=owner_api.encode(approved2);filename2="factory-loadout-native-r2.json";(staged/filename2).write_bytes(data2)
        manifest["entries"].append({"id":"factory-loadout-native","revision":2,"file":filename2,"sha256":owner_api.digest(data2)})
        (staged/"catalog-v1.json").write_bytes(owner_api.encode(manifest))
        latest=bundle.entries(owner_api)[0];assert latest["ref"]["revision"]==2
        assert bundle.resolve(row["ref"],owner_api)["document"]==bundled
        # Tampered bytes/path are refused rather than silently used.
        (staged/filename).write_bytes(payload+b" ")
        try:bundle.entries(owner_api)
        except owner_api.Rejected as exc:assert str(exc)=="BUNDLED_LOADOUT_DIGEST_MISMATCH"
        else:raise AssertionError("tampered package accepted")
        (staged/filename).write_bytes(payload)
    runner=Path(temp)/"factory_runner.py"
    runner.write_text(f"""import sys
from pathlib import Path
sys.path.insert(0,{str(SCRIPT.parent)!r})
import bundled_loadout_contract as b
b.CATALOG=Path({str(staged)!r})
import creation_archive as a
sys.exit(a.main())
""")
    rich_base=Path(temp)/"rich-user";rich_base.mkdir()
    rich=Bridge(rich_base,runner);window.setProperty("archiveOwner",rich);rich.read();wait(rich);QTest.qWait(150)
    assert rich.snapshot["factoryLoadouts"][0]["id"]=="factory-loadout-native"
    assert not (rich_base/"post-apollo").exists()
    click(find(pane,"creationStationLoadoutEntry_factory-loadout-native"));click(find(pane,"creationStationLoadoutEdit"));wait(rich);QTest.qWait(130)
    assert surface.property("loadoutActive") and not surface.property("factoryLoadout") and not surface.property("loadoutDirty")
    assert surface.property("selectedModeId")=="palette" and not (rich_base/"post-apollo").exists()
    palette=find(surface,"creationStationPaletteDraft");assert variant(palette.property("document"))["palette"]==derived["palette"]
    assert palette.selectRole("red") and palette.editHsv(.71,.8,.9)
    assert surface.selectWorkshopMode("saved");QTest.qWait(100)
    pane=find(surface,"creationStationLoadoutPane")
    assert find(pane,"creationStationLoadoutName").property("text")=="Native Reviewed Copy"
    click(find(pane,"creationStationLoadoutSave"));wait(rich);QTest.qWait(130)
    assert rich.last["ok"],rich.last
    richdoc=rich.last["document"];richref=rich.last["published"]
    assert richdoc["derivedFrom"]==latest["ref"] and richref["revision"]==1
    assert richdoc["widgets"]==derived["widgets"] and richdoc["modules"]==derived["modules"] and richdoc["shared"]==derived["shared"]
    assert len(rich.snapshot["loadouts"])==1 and rich.snapshot["factoryLoadouts"][0]["ref"]==latest["ref"]
    assert not surface.property("loadoutDirty") and window.property("captures")==2
    click(find(pane,"creationStationLoadoutEdit"))
    restarted=Bridge(rich_base,runner);window.setProperty("archiveOwner",restarted);restarted.read();wait(restarted);QTest.qWait(100)
    click(find(pane,"creationStationLoadoutEntry_native-reviewed-copy"));click(find(pane,"creationStationLoadoutEdit"));wait(restarted);QTest.qWait(100)
    assert surface.property("loadoutActive") and variant(palette.property("document"))["palette"]==richdoc["palette"]
    assert not surface.property("loadoutDirty")
    # Every shipped rich default, when present, also enters the actual editor
    # from its packaged receipt, not merely the synthetic catalog fixture.
    shipped=next((r for r in owner_api.factory_catalog.entries(owner_api) if r.get("default") and r["ref"]["version"]==4),None)
    if shipped:
        assert surface.selectWorkshopMode("saved");QTest.qWait(100)
        pane=find(surface,"creationStationLoadoutPane");click(find(pane,"creationStationLoadoutEdit"))
        actual_base=Path(temp)/"shipped-default-user";actual_base.mkdir()
        actual=Bridge(actual_base);window.setProperty("archiveOwner",actual);actual.read();wait(actual);QTest.qWait(100)
        click(find(pane,"creationStationLoadoutEntry_"+shipped["id"]));click(find(pane,"creationStationLoadoutEdit"));wait(actual);QTest.qWait(100)
        assert surface.property("loadoutActive") and not surface.property("factoryLoadout") and not surface.property("loadoutDirty")
        assert not (actual_base/"post-apollo").exists()
        shipped_doc=owner_api.factory_catalog.resolve(shipped["ref"],owner_api)["document"]
        assert variant(palette.property("document"))["palette"]==shipped_doc["palette"]
        assert surface.selectWorkshopMode("surface");QTest.qWait(100)
        selected=variant(surface.property("loadoutTargetFrame"))
        specimen=find(surface,"creationStationLoadoutActualFramePreview")
        assert specimen.property("fillColor").name().upper()==selected["fill"]["color"][:7]
        assert surface.selectWorkshopMode("palette");QTest.qWait(100)
        assert palette.selectRole("red") and palette.editHsv(.44,.8,.9)
        assert surface.selectWorkshopMode("saved");QTest.qWait(100)
        pane=find(surface,"creationStationLoadoutPane")
        click(find(pane,"creationStationLoadoutSave"));wait(actual);QTest.qWait(100)
        assert actual.last["ok"],actual.last
        authored=actual.last["document"];authored_ref=actual.last["published"]
        assert authored["derivedFrom"]==shipped["ref"]
        assert all(authored[k]==shipped_doc[k] for k in ("widgets","modules","shared","omissions"))
        assert actual.snapshot["factoryLoadouts"][0]["ref"]==shipped["ref"] and len(actual.snapshot["loadouts"])==1
        assert not surface.property("loadoutDirty")
        click(find(pane,"creationStationLoadoutEdit"));assert not surface.property("loadoutActive")
        actual_fresh=Bridge(actual_base);window.setProperty("archiveOwner",actual_fresh);actual_fresh.read();wait(actual_fresh);QTest.qWait(100)
        click(find(pane,"creationStationLoadoutEntry_"+authored_ref["id"]));click(find(pane,"creationStationLoadoutEdit"));wait(actual_fresh);QTest.qWait(100)
        assert surface.property("loadoutActive") and variant(palette.property("document"))["palette"]==authored["palette"]
        assert owner_api.factory_catalog.resolve(shipped["ref"],owner_api)["document"]==shipped_doc
        print("PASS: packaged rich default actual editor, derived Save and restart, all target receipts retained")
    window.close()
print("PASS: actual Qt running frame/dock override colors, shared tokens, partial inventory, no automatic capture, exact owner Save/restart/Inspect/revision, private title excluded, bound editor palette/font edits, derived revision/reopen, unchanged activation")
