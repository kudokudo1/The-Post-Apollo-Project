#!/usr/bin/env python3
"""Single native click hydrates exact form/typography/animation archive drafts."""
import json,os,sys,tempfile,subprocess
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,Property,Signal,Slot,QPoint,QPointF,QUrl,Qt,QTimer
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem
from PySide6.QtTest import QTest
ROOT=Path(__file__).resolve().parents[2]
SCRIPT=ROOT/"scripts/hologram/creation_archive.py"
def variant(x):return x.toVariant() if hasattr(x,"toVariant") else x
def call(base,request):
    result=subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(request)+"\n",text=True,capture_output=True,
        env={**os.environ,"XDG_DATA_HOME":str(base)})
    reply=json.loads(result.stdout);assert reply["ok"],reply;return reply
class Bridge(QObject):
    changed=Signal();published=Signal("QVariant","QVariant");assetOpened=Signal("QVariant","QVariant");formOpened=Signal("QVariant","QVariant")
    def __init__(self,base,eng):
        super().__init__();self.base=base;self.eng=eng;self._snapshot=eng.evaluate("("+json.dumps(call(base,{"operation":"read"})["snapshot"])+")");self._busy=False;self.opens=[]
    @Property("QVariant",notify=changed)
    def snapshot(self):return self._snapshot
    @Property(bool,notify=changed)
    def busy(self):return self._busy
    @Property(str,notify=changed)
    def notice(self):return ""
    @Slot("QVariant",str,result=bool)
    def openAsset(self,ref,action):return self.open("open-asset",variant(ref),action)
    @Slot("QVariant",str,result=bool)
    def openForm(self,ref,action):return self.open("open-form",variant(ref),action)
    def open(self,op,ref,action):
        if self._busy:return False
        self._busy=True;self.opens.append((op,ref,action));self.changed.emit()
        def finish():
            result=call(self.base,{"operation":op,"ref":ref});self._busy=False;self.changed.emit()
            entry=self.eng.evaluate("("+json.dumps(result["entry"])+")")
            submitted=self.eng.evaluate("("+json.dumps({"ref":ref,"action":action})+")")
            (self.assetOpened if op=="open-asset" else self.formOpened).emit(entry,submitted)
        QTimer.singleShot(10,finish);return True
app=QGuiApplication([])
with tempfile.TemporaryDirectory(prefix="direct-catalog-native-") as folder:
    base=Path(folder)/"data";base.mkdir()
    empty=call(base,{"operation":"read"})["snapshot"]
    shape=dict(id="base",logicalWidth=390,logicalHeight=180,centerX=0,centerY=0,cornerRadius=0,chamferCut=0,
        lastRadius=24,lastChamfer=24,ellipse=True,polygonSides=0,lastPolygonSides=6,starPoints=0,lastStarPoints=4,starInner=453,
        starCurved=True,appliedTexture=None,textureEnabled=False,positiveLayers=[],selectedPositiveId="base",negativeHoles=[],selectedNegativeId="",format=None)
    form={"kind":"hologram-canvas-form","version":1,"id":"canvas-draft","revision":0,"assembly":{"shapes":[shape],
        "selectedShapeId":"base","nextShape":1,"nextPositiveLayer":1,"nextNegativeHole":1,"ingredients":[]}}
    first=call(base,{"operation":"save-form","displayName":"Direct Form","draft":form,"sourceRef":None,"expected":empty["archiveReceipt"]})
    second_form=json.loads(json.dumps(form));second_form["assembly"]["shapes"][0]["logicalWidth"]=420
    two=call(base,{"operation":"save-form","displayName":"Second Form","draft":second_form,"sourceRef":None,"expected":first["snapshot"]["archiveReceipt"]})
    typ=dict(version=1,id="typography-draft",revision=0,kind="hologram-typography-preset",
        font=dict(kind="system-default",family="",pixelSize=23,bold=True,italic=False),
        ink=dict(plain="#4231CC",styled="#1322FF"),halo=dict(mode="solid",color="#FF3511",strengthPercent=147))
    # Read exact contract kind from canonical owner module, not guessed.
    sys.path.insert(0,str(SCRIPT.parent));import typography_preset_contract as TC
    typ["kind"]=TC.KIND
    three=call(base,{"operation":"save-asset","domain":TC.DOMAIN,"displayName":"Direct Typography","draft":typ,
        "sourceRef":None,"expected":two["snapshot"]["archiveReceipt"]})
    import animation_asset_contract as AC
    tracks={k:[dict(time=0,value=1000 if k in ("opacity","scale") else 0,easing="linear"),
        dict(time=1000,value=1000 if k in ("opacity","scale") else 0,easing="linear")] for k in AC.TRACKS}
    tracks["rotation"].insert(1,dict(time=530,value=118,easing="hold"))
    anim=dict(kind=AC.KIND,version=1,id="animation-draft",revision=0,recipe=dict(version=1,durationMs=3200,tracks=tracks))
    four=call(base,{"operation":"save-asset","domain":AC.DOMAIN,"displayName":"Direct Animation","draft":anim,
        "sourceRef":None,"expected":three["snapshot"]["archiveReceipt"]})
    import profile_store_candidate as PO
    import widget_look_contract as LOOK
    palette=PO.seed_palette(2);palette["id"]="creation-station-draft";palette["palette"]["red"]="#123456"
    five=call(base,{"operation":"save","displayName":"Direct Colors","draft":palette,"sourceKind":"original","sourceRef":None,
        "extraCount":0,"expected":four["snapshot"]["archiveReceipt"]})
    look=LOOK.root(PO);look["id"]="creation-station-look-draft";look["parent"]=LOOK.parent(PO)
    colors=PO.seed_palette(2);colors["id"]="creation-station-draft";colors["palette"]["black"]="#141414"
    look["sections"]["color"]={"kind":"unsaved-color-draft","document":colors}
    look["sections"]["canvas"].update(previewWidth=420,previewHeight=240,radius=24)
    look["sections"]["fonts"].update(pixelSize=18,bold=True,previewGlow={"strengthPercent":70,"colorRole":"blue"})
    six=call(base,{"operation":"save-look","displayName":"Direct Look","draft":look,"sourceRef":None,"expected":five["snapshot"]["archiveReceipt"]})
    state=(base/"post-apollo/hologram/state.json").read_bytes()
    stub=Path(folder)/"Quickshell";stub.mkdir()
    (stub/"qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\nLazyLoader 1.0 LazyLoader.qml\n")
    (stub/"Stub.qml").write_text("import QtQuick\nItem {}\n")
    (stub/"LazyLoader.qml").write_text("import QtQuick\nLoader { id: deferred; default property alias body: deferred.sourceComponent }\n")
    eng=QQmlApplicationEngine();eng.addImportPath(folder)
    eng.load(QUrl.fromLocalFile(str(ROOT/"tests/components/creation_station_mode_rail_native_harness.qml")))
    assert eng.rootObjects();window=eng.rootObjects()[0]
    window.resize(1340,900);window.setProperty("workshopWidth",1120);window.setProperty("workshopHeight",740)
    bridge=Bridge(base,eng);window.setProperty("archiveOwner",bridge);QTest.qWait(120)
    def visual(item,name):
        if item.objectName()==name:return item
        if isinstance(item,QQuickItem):
            for child in item.childItems():
                found=visual(child,name)
                if found is not None:return found
        return None
    def find(root,name):
        r=root.findChild(QObject,name) or visual(root,name);assert r is not None,name;return r
    def click(item):
        p=item.mapToScene(QPointF(item.width()/2,item.height()/2));QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(p.x()),round(p.y())))
        QTest.qWait(160)
    def wait():
        for _ in range(100):
            if not bridge.busy:QTest.qWait(80);return
            QTest.qWait(25)
        raise AssertionError("open timed out")
    click(find(window,"postApolloCreationStationButton"));surface=find(window,"creationStationWidgetFrame")
    click(find(surface,"creationStationMode_surface"));click(find(surface,"creationStationCanvasMode_forms"))
    canvas=find(surface,"creationStationCanvasDraft");pane=find(surface,"creationStationFormArchivePane")
    click(find(pane,"creationStationFormEntry_"+first["published"]["id"]));wait()
    assert variant(canvas.property("formSourceRef"))==first["published"] and variant(canvas.property("baseShape"))["logicalWidth"]==390
    assert len(bridge.opens)==1
    assert canvas.setDimension("width",400)
    count=len(bridge.opens);click(find(pane,"creationStationFormEntry_"+two["published"]["id"]));wait()
    assert len(bridge.opens)==count and variant(canvas.property("baseShape"))["logicalWidth"]==400 and canvas.property("formDirty")
    click(find(pane,"creationStationFormDiscardLoad"));wait()
    assert variant(canvas.property("formSourceRef"))==two["published"] and variant(canvas.property("baseShape"))["logicalWidth"]==420
    # Saved Typography in Library edits only local FontDraft and navigates to Fonts.
    click(find(surface,"creationStationMode_saved"));click(find(surface,"creationStationLibraryMode_archive"));click(find(surface,"creationStationArchiveKind_typography"))
    pane=find(surface,"creationStationTypographyCatalog")
    click(find(pane,"creationStationTypographyEntry_"+three["published"]["id"]));wait()
    font=find(surface,"creationStationFontDraft");session=find(surface,"creationStationTypographySession")
    assert font.property("size")==23 and font.property("glow")==147 and variant(session.property("sourceRef"))==three["published"]
    assert len(bridge.opens)==count+2
    # Dirty typography row click must never discard independently edited ink/size.
    assert font.setNumber("size",31)
    click(find(surface,"creationStationFontSavedTab"))
    pane=find(surface,"creationStationTypographyCatalog")
    before=len(bridge.opens);click(find(pane,"creationStationTypographyEntry_"+three["published"]["id"]));wait()
    assert len(bridge.opens)==before and font.property("size")==31 and session.property("dirty")
    # Saved Animation click starts the previously dormant editor and loads once.
    click(find(surface,"creationStationMode_textures"));click(find(surface,"creationStationMagickMode_effects"))
    click(find(surface,"creationStationFxSource_animation-asset:"+four["published"]["id"]));wait()
    animation=find(surface,"creationStationAnimationDraft")
    assert variant(animation.property("sourceRef"))==four["published"] and variant(animation.property("recipe"))["durationMs"]==3200
    assert len(bridge.opens)==count+3 and not animation.property("playing")
    assert animation.setDuration(4100)
    before=len(bridge.opens);click(find(surface,"creationStationFxSource_animation-asset:"+four["published"]["id"]));wait()
    assert len(bridge.opens)==before and variant(animation.property("recipe"))["durationMs"]==4100 and animation.property("dirty")
    assert (base/"post-apollo/hologram/state.json").read_bytes()==state
    window.close()
    # Fresh local draft: Library Colors and Widget Looks direct row loads
    # use the existing exact catalog document, never an active Apply.
    eng2=QQmlApplicationEngine();eng2.addImportPath(folder)
    eng2.load(QUrl.fromLocalFile(str(ROOT/"tests/components/creation_station_mode_rail_native_harness.qml")))
    window=eng2.rootObjects()[0];window.resize(1340,900);window.setProperty("workshopWidth",1120);window.setProperty("workshopHeight",740)
    bridge2=Bridge(base,eng2);window.setProperty("archiveOwner",bridge2);QTest.qWait(120)
    click(find(window,"postApolloCreationStationButton"));surface=find(window,"creationStationWidgetFrame")
    click(find(surface,"creationStationMode_saved"));click(find(surface,"creationStationLibraryMode_archive"))
    click(find(surface,"creationStationArchiveKind_colors"))
    click(find(surface,"creationStationArchiveEntry_"+five["published"]["id"]))
    palette_owner=find(surface,"creationStationPaletteDraft")
    assert variant(palette_owner.property("sourceReceipt"))==five["published"] and palette_owner.property("selectedHex")=="#123456"
    assert not palette_owner.property("draftDirty")
    click(find(surface,"creationStationArchiveKind_looks"))
    click(find(surface,"creationStationLookArchiveEntry_"+six["published"]["id"]))
    assert variant(surface.property("lookSourceRef"))==six["published"],(surface.property("directLookDirty"),surface.property("lookNotice"),find(surface,"creationStationLookArchivePane").property("loadNotice"),palette_owner.property("draftDirty"),find(surface,"creationStationCanvasDraft").property("formDirty"),find(surface,"creationStationTextureDraft").property("materialDirty"),find(surface,"creationStationTypographySession").property("dirty"))
    assert variant(find(surface,"creationStationCanvasDraft").property("baseShape"))["logicalWidth"]==420
    assert not surface.property("directLookDirty")
    assert find(surface,"creationStationCanvasDraft").setDimension("width",430)
    click(find(surface,"creationStationLookArchiveEntry_"+six["published"]["id"]))
    assert variant(find(surface,"creationStationCanvasDraft").property("baseShape"))["logicalWidth"]==430
    assert surface.property("directLookDirty")
    assert (base/"post-apollo/hologram/state.json").read_bytes()==state
    window.close()
print("PASS: one pointer loads Form, Typography and cold Animation; dirty row refusal/discard and exact read-only owner state")
