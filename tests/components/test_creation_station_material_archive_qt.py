#!/usr/bin/env python3
"""Actual Material catalog pointers and real isolated Hologram subprocess custody."""
import json,os,sys,tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,Property,Signal,Slot,QPoint,QPointF,QProcess,QProcessEnvironment,QUrl,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem
from PySide6.QtTest import QTest
ROOT=Path(__file__).resolve().parents[2]
SCRIPT=ROOT/"scripts/hologram/creation_archive.py"
DOMAIN="authoring-material"
def v(value):return value.toVariant() if hasattr(value,"toVariant") else value
def qml_json(value):
    # QML JSON.stringify serializes integral JS numbers without a decimal.
    # PySide QVariant conversion represents some of these as Python floats.
    if type(value) is float and value.is_integer():return int(value)
    if type(value) is dict:return {k:qml_json(x) for k,x in value.items()}
    if type(value) is list:return [qml_json(x) for x in value]
    return value
class Bridge(QObject):
    changed=Signal();published=Signal("QVariant","QVariant");assetOpened=Signal("QVariant","QVariant");formOpened=Signal("QVariant","QVariant")
    def __init__(self,base):
        super().__init__();self.base=base;self._snapshot=None;self._busy=False;self._notice="";self.last=None;self.requests=[]
    @Property("QVariant",notify=changed)
    def snapshot(self):return self._snapshot
    @Property(bool,notify=changed)
    def busy(self):return self._busy
    @Property(str,notify=changed)
    def notice(self):return self._notice
    @Slot(result=bool)
    def read(self):return self.submit({"operation":"read"})
    @Slot("QVariant",result=bool)
    def save(self,request):return self.submit(v(request))
    @Slot("QVariant",str,result=bool)
    def openAsset(self,ref,action):return self.submit({"operation":"open-asset","ref":v(ref)},action)
    def submit(self,request,action=""):
        if self._busy:return False
        self._busy=True;self.changed.emit();self.requests.append(request)
        p=QProcess(self);p.setProgram(sys.executable);p.setArguments(["-B",str(SCRIPT)])
        env=QProcessEnvironment.systemEnvironment();env.insert("XDG_DATA_HOME",str(self.base));p.setProcessEnvironment(env)
        def started():p.write((json.dumps(qml_json(request))+"\n").encode());p.closeWriteChannel()
        def finish(*_):
            self.last=json.loads(bytes(p.readAllStandardOutput()));self._busy=False
            if self.last["ok"] and "snapshot" in self.last:self._snapshot=self.last["snapshot"]
            self._notice="" if self.last["ok"] else self.last["reason"];self.changed.emit()
            if self.last["ok"] and request["operation"]=="save-asset":self.published.emit(self.last,request)
            if self.last["ok"] and request["operation"]=="open-asset":self.assetOpened.emit(self.last["entry"],{"ref":request["ref"],"action":action})
            p.deleteLater()
        p.started.connect(started);p.finished.connect(finish);p.start();return True
def wait(bridge):
    for _ in range(250):
        if not bridge.busy:QTest.qWait(120);return
        QTest.qWait(20)
    raise AssertionError("owner timeout")
def visual(item,name):
    if item.objectName()==name:return item
    if isinstance(item,QQuickItem):
        for child in item.childItems():
            found=visual(child,name)
            if found is not None:return found
    return None
def find(item,name):
    result=item.findChild(QObject,name) or visual(item,name)
    assert result is not None,name;return result
app=QGuiApplication([])
with tempfile.TemporaryDirectory(prefix="material-catalog-native-") as temp:
    base=Path(temp)/"data";base.mkdir()
    stub=Path(temp)/"Quickshell";stub.mkdir()
    (stub/"qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\nLazyLoader 1.0 LazyLoader.qml\n")
    (stub/"Stub.qml").write_text("import QtQuick\nItem {}\n")
    (stub/"LazyLoader.qml").write_text("import QtQuick\nLoader { id: deferred; default property alias body: deferred.sourceComponent }\n")
    def start():
        engine=QQmlApplicationEngine();engine.addImportPath(temp)
        engine.load(QUrl.fromLocalFile(str(ROOT/"tests/components/creation_station_mode_rail_native_harness.qml")))
        assert engine.rootObjects();window=engine.rootObjects()[0]
        window.resize(1340,900);window.setProperty("workshopWidth",1120);window.setProperty("workshopHeight",740)
        bridge=Bridge(base);window.setProperty("archiveOwner",bridge);bridge.read();wait(bridge)
        return engine,window,bridge
    def click(item,x=None,y=None):
        p=item.mapToScene(QPointF(item.width()/2 if x is None else x,item.height()/2 if y is None else y))
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(p.x()),round(p.y())));QTest.qWait(90)
    def name(text):
        field=find(catalog,"creationStationMaterialName");click(field)
        QTest.keyClick(window,Qt.Key_A,Qt.ControlModifier)
        for char in text:QTest.keyClick(window,getattr(Qt,"Key_"+char.upper()) if char!=" " else Qt.Key_Space)
        assert field.property("text").lower()==text.lower()
    def path():
        click(find(window,"postApolloCreationStationButton"));surface=find(window,"creationStationWidgetFrame")
        click(find(surface,"creationStationMode_textures"));click(find(surface,"creationStationMagickMode_textures"))
        return surface,find(surface,"creationStationMaterialCatalog"),find(surface,"creationStationTextureDraft")
    def image():
        specimen=find(surface,"creationStationTextureSpecimen")
        p=specimen.mapToScene(QPointF(4,4));QTest.qWait(200)
        return window.grabWindow().copy(round(p.x()),round(p.y()),int(specimen.width())-8,int(specimen.height())-8)
    def selection(object_name):
        item=find(catalog,object_name);item.forceActiveFocus();QTest.qWait(80);click(item)
    engine,window,bridge=start();surface,catalog,draft=path()
    assert not draft.property("materialDirty") and not (base/"post-apollo").exists()
    # Explicit factory selection then Load, without changing existing draft on row click.
    listing=find(catalog,"creationStationMaterialCatalogScroll")
    listing.setProperty("contentY",listing.property("contentHeight")-listing.height());QTest.qWait(120)
    selection("creationStationTexturePreset_copper")
    assert draft.property("pattern")=="copper"
    slider=find(surface,"creationStationTextureSlider_oxidation");click(slider,slider.width()*.57)
    click(find(surface,"creationStationCopperPixelArt"))
    assert draft.property("materialDirty") and draft.property("pixelArt")
    doc=v(draft.property("currentMaterialDocument"));assert doc["recipe"]["layers"][0]["oxidation"]>400
    name("Weathered Copper")
    saved_image=image();click(find(catalog,"creationStationMaterialSave"));wait(bridge)
    assert bridge.last["ok"],bridge.last
    ref=bridge.last["published"];assert not draft.property("materialDirty") and ref["revision"]==1,(draft.property("materialNotice"),v(draft.property("materialSourceRef")),v(draft.property("currentMaterialDocument")),bridge.last["document"],v(draft.property("materialBaseline")))
    assert v(draft.property("materialSourceRef"))==ref
    assert find(catalog,"creationStationMaterialEntry_"+ref["id"]).property("selected")
    # New material is visible; Discard restores previous actual saved source.
    click(find(catalog,"creationStationMaterialNew"));assert draft.property("materialNew")
    assert find(catalog,"creationStationMaterialDraftRow").property("selected")
    click(find(catalog,"creationStationMaterialDiscard"));assert v(draft.property("materialSourceRef"))==ref
    assert image()==saved_image
    # Material catalog remains the same instance and selection across methods.
    for mode in ("draw","generate","info","build"):
        click(find(surface,"creationStationTextureMode_"+mode))
        assert find(surface,"creationStationMaterialCatalog") is catalog
        assert draft.property("materialCatalogId")=="asset:"+ref["id"]
    # Fresh shell window and separate owner subprocess, no implicit load.
    window.close();engine2,window,bridge=start();surface,catalog,draft=path()
    assert draft.property("pattern")=="grain"
    selection("creationStationMaterialEntry_"+ref["id"])
    wait(bridge)
    assert bridge.last["ok"] and v(draft.property("materialSourceRef"))==ref
    assert v(draft.property("currentMaterialDocument"))==doc and image()==saved_image
    # A preview-only image cannot silently become a durable material.
    receipt={"version":1,"kind":"hologram-local-texture-preview-v1","source":{"sha256":"a"*64,"format":"PNG","width":1,"height":1},
        "preview":{"sha256":"b"*64,"width":1,"height":1},"png":"iVBORw0KGgoAAA=="}
    # The existing import owner validated this receipt shape; do not read
    # arbitrary local files or invent support for its authored storage.
    draft.setProperty("importedTexture",receipt);QTest.qWait(70)
    assert draft.property("materialDirty") and not find(catalog,"creationStationMaterialSave").property("enabled")
    before=len(bridge.requests);click(find(catalog,"creationStationMaterialSave"));assert len(bridge.requests)==before
    click(find(catalog,"creationStationMaterialDiscard"));assert draft.property("importedTexture") is None
    # Exact saved recipe is the actual selected Shape and Positive texture.
    click(find(surface,"creationStationMode_surface"));click(find(surface,"creationStationCanvasMode_shape"))
    canvas=find(surface,"creationStationCanvasDraft")
    click(find(surface,"creationStationCanvasApplyTexture"))
    assert v(canvas.property("appliedTexture"))==doc["recipe"]
    click(find(surface,"creationStationCanvasMode_layers"))
    assert canvas.addPositiveLayer("#556677")
    QTest.qWait(100)
    positive=find(surface,"creationStationPositiveToolsScroll");toggle=find(surface,"creationStationPositiveTextureToggle")
    target=toggle.mapToItem(positive.property("contentItem"),QPointF(0,0)).y()
    positive.setProperty("contentY",max(0,min(target-20,positive.property("contentHeight")-positive.height())))
    QTest.qWait(100);click(toggle)
    assert v(canvas.property("selectedPositiveLayer"))["appliedTexture"]==doc["recipe"]
    click(find(surface,"creationStationMode_textures"))
    catalog=find(surface,"creationStationMaterialCatalog")
    click(find(surface,"creationStationTexturePreview_form"))
    form=find(surface,"creationStationTextureGeometryPreview")
    assert form and v(form.property("recipe"))==doc["recipe"]
    click(find(surface,"creationStationTexturePreview_form"))
    # New revision exact same logical ID and changed oxidation.
    slider=find(surface,"creationStationTextureSlider_oxidation");click(slider,slider.width()*.8)
    click(find(catalog,"creationStationMaterialSave"));wait(bridge)
    assert bridge.last["ok"] and bridge.last["published"]["id"]==ref["id"] and bridge.last["published"]["revision"]==2
    # Explicit Save As name creates a distinct ID, not a rename.
    click(find(catalog,"creationStationMaterialSaveAs"));name("Forest Alloy")
    click(find(catalog,"creationStationMaterialSave"));wait(bridge)
    assert bridge.last["ok"] and bridge.last["published"]["id"]!=ref["id"]
    # User-owned material can be selected and actually composed, preserving
    # immutable source receipt and remapping layer IDs.
    click(find(catalog,"creationStationMaterialAdd"))
    selection("creationStationMaterialEntry_"+ref["id"]);wait(bridge)
    assert len(v(draft.property("recipe"))["layers"])==2
    assert v(draft.property("currentMaterialDocument"))["ingredients"][0]["ref"]["id"]==ref["id"]
    assert draft.property("materialDirty") and not find(catalog,"creationStationMaterialLoad").property("enabled")
    before=len(bridge.requests);retained=v(draft.property("currentMaterialDocument"))
    selection("creationStationMaterialEntry_"+ref["id"]);wait(bridge)
    assert len(bridge.requests)==before and v(draft.property("currentMaterialDocument"))==retained
    click(find(catalog,"creationStationMaterialDiscard"));assert not draft.property("materialDirty")
    # Small format has distinct real gutter, controls and preview.
    window.setProperty("workshopWidth",620);window.setProperty("workshopHeight",430);QTest.qWait(160)
    catalog=find(surface,"creationStationMaterialCatalog");listing=find(catalog,"creationStationMaterialCatalogScroll")
    rail=find(catalog,"creationStationMaterialCatalogScrollbar")
    assert not catalog.property("verticalCatalog") and rail.y()>=listing.height()-1
    assert find(catalog,"creationStationMaterialSave").isVisible()
    window.close()
print("PASS: real Material name, Save, New/Discard, explicit cold Load, stable revision, Save As, actual layer combine, method continuity and compact controls")
