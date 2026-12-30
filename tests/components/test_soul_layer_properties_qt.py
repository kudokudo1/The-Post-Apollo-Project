"""Actual type-aware Layer Properties and native draft export filtering."""
import os,tempfile,json
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QEvent,Qt,QCoreApplication,QPointF
from PySide6.QtGui import QGuiApplication,QKeyEvent
from PySide6.QtQuick import QQuickWindow
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest
app=QGuiApplication([]);engine=QQmlApplicationEngine()
with tempfile.TemporaryDirectory() as d:
    # Bare Qt only lacks the unused Quickshell external process boundary.
    # No renderer, document, keyboard or TextInput replacement.
    q=Path(d)/"Quickshell";q.mkdir();(q/"qmldir").write_text("module Quickshell\nsingleton Quickshell 1.0 Quickshell.qml\n")
    (q/"Quickshell.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject {function shellPath(p){return p}}\n")
    io=q/"Io";io.mkdir();(io/"qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nStdioCollector 1.0 StdioCollector.qml\n")
    (io/"Process.qml").write_text("import QtQuick\nQtObject{property bool running:false;property bool stdinEnabled:false;property var command;property var stdout;signal started();signal exited(int code);onRunningChanged:if(running)throw 'unexpected process';function write(v){throw 'unexpected write'}}\n")
    (io/"StdioCollector.qml").write_text("import QtQuick\nQtObject{property string text:''}\n")
    # CPU location service is not exercised; keep it explicitly unavailable.
    location=Path(d)/"qs"/"services"/"location";location.mkdir(parents=True)
    (location/"qmldir").write_text("module qs.services.location\nsingleton PlaceRegistry 1.0 PlaceRegistry.qml\n")
    (location/"PlaceRegistry.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject{readonly property string storageState:'unavailable';readonly property var effectivePlace:null}\n")
    engine.addImportPath(d)
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_layer_properties_harness.qml").resolve())))
    assert engine.rootObjects();window=engine.rootObjects()[0];QTest.qWait(250)
    def find(name):
        items=[window.contentItem()]
        while items:
            i=items.pop()
            if i.objectName()==name:return i
            items.extend(i.childItems())
        raise AssertionError(name)



    import base64,subprocess,sys
    def state():return json.loads(window.state())
    def layer():return next(l for l in state()["layers"] if l["id"]==state()["selected"])
    def find_overlay(name):
        return find(name)
    def ensure_visible(item):
        try:
            scroll=find("soulLayerPropertiesScroll")
            point=item.mapToItem(scroll,QPointF(0,0));y=point.y()+scroll.property("contentY")
            if point.y()<0 or point.y()+item.height()>scroll.height():
                scroll.setProperty("contentY",max(0,min(y,scroll.property("contentHeight")-scroll.height())));QTest.qWait(90)
        except AssertionError:pass
    def click(name):
        i=find(name);ensure_visible(i) if name.startswith("soulLayerProperty") and "Option_" not in name and name not in ("soulLayerPropertiesApply","soulLayerPropertiesCancel") else None
        point=i.mapToScene(QPointF(i.width()/2,i.height()/2)).toPoint()
        assert i.isVisible() and 0<=point.x()<window.width() and 0<=point.y()<window.height(),(name,point)
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,point);QTest.qWait(100)
    def fill(name,text):
        click(name);QTest.keyClick(window,Qt.Key_A,Qt.ControlModifier)
        for char in text:QCoreApplication.sendEvent(window,QKeyEvent(QEvent.KeyPress,ord(char.upper()),Qt.NoModifier,char));QCoreApplication.sendEvent(window,QKeyEvent(QEvent.KeyRelease,ord(char.upper()),Qt.NoModifier,char))
        assert find(name).property("text")==text,(name,find(name).property("text"))
    def open_props():
        click("soulLayerGear_"+state()["selected"]);assert find("soulLayerPropertyName").isVisible()
    def wait(name,callback):
        assert callback()
        for _ in range(160):
            QTest.qWait(40)
            val=window.property(name)
            if val is not None:
                val=val.toVariant() if hasattr(val,"toVariant") else val
                if val:return val
        raise AssertionError((name,window.property("error")))
    def bytes_export(guide=False):return base64.b64decode(wait("exportTile",lambda:window.exportImage(guide))["rgba"])
    def bytes_video(index):return base64.b64decode(wait("videoFrame",lambda:window.exportVideo(index))["rgba"])
    def px(data,x,y):return tuple(data[(y*120+x)*4:(y*120+x)*4+4])
    def key(k,mods=Qt.ControlModifier):
        find("soulWorkspaceViewport").forceActiveFocus();QTest.keyClick(window,k,mods);QTest.qWait(120)
    assert window.prep();QTest.qWait(120);before=state()
    # Deliberate native Shift-click adds the other row while preserving primary.
    row=find("soulLayerEntry_layer-1");point=row.mapToScene(QPointF(row.width()/2,row.height()/2)).toPoint()
    QTest.mouseClick(window,Qt.LeftButton,Qt.ShiftModifier,point);QTest.qWait(100)
    before=state();assert set(before["mergeSelection"])=={"layer-1","layer-2"} and before["selected"]=="layer-2"
    # Every visible layer gear targets its own row without changing active ink or selection.
    click("soulLayerGear_layer-1");assert find("soulLayerPropertyName").property("text")==before["layers"][0]["name"]
    assert state()["selected"]==before["selected"]
    model=find("soulLayerPropertyTag").property("model")
    model=model.toVariant() if hasattr(model,"toVariant") else model
    names=[r["id"] for r in model]
    assert names[names.index("blue"):names.index("rose")+1]==["blue","purple","magenta","rose"] and "black" in names and "dark" not in names
    fill("soulLayerPropertyName","Other layer");click("soulLayerPropertiesApply")
    assert state()["layers"][0]["name"]=="Other layer" and state()["selected"]==before["selected"] and state()["mergeSelection"]==before["mergeSelection"]
    key(Qt.Key_Z);assert state()["layers"]==before["layers"] and state()["selected"]==before["selected"]
    click("soulLayerEntry_layer-2");assert not state()["mergeSelection"];before=state()
    open_props();fill("soulLayerPropertyName","Sketch");click("soulLayerPropertyDraft");click("soulLayerPropertiesCancel")
    assert state()["layers"]==before["layers"]
    open_props();fill("soulLayerPropertyName","Sketch");click("soulLayerPropertyDraft");click("soulLayerPropertiesApply")
    after=state();assert layer()["name"]=="Sketch" and layer()["draftLayer"] is True and layer()["visible"] is True
    assert layer()["content"]==before["layers"][1]["content"] and not window.mergeAllowed()
    assert after["history"][-1]["label"]=="Layer properties"
    editor=wait("editorBytes",lambda:window.editor())
    assert px(editor,60,60)==(0,255,0,255) and px(editor,15,15)==(255,0,0,255)
    alpha=bytes_export()
    assert px(alpha,60,60)==(0,0,0,0) and px(alpha,15,15)==(255,0,0,255)
    guide=bytes_export(True)
    assert px(guide,60,60)[1]!=255 and px(guide,15,15)==(255,0,0,255)
    frame0=bytes_video(0);frame1=bytes_video(after["frameCount"]-1)
    assert px(frame0,60,60)[1]!=255 and px(frame1,60,60)[1]!=255 and px(frame1,15,15)==(255,0,0,255)
    key(Qt.Key_Z);assert state()["layers"]==before["layers"] and px(bytes_export(),60,60)==(0,255,0,255)
    key(Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier);assert state()["layers"]==after["layers"] and px(bytes_export(),60,60)==(0,0,0,0)
    assert window.locked(True);QTest.qWait(80);open_props();assert not find("soulLayerPropertiesApply").isEnabled();click("soulLayerPropertiesCancel");assert window.locked(False)
    assert window.addCoverage();QTest.qWait(80);open_props();fill("soulLayerPropertyTint","#ef1234");click("soulLayerPropertyDraft");click("soulLayerPropertiesApply")
    coverage=layer();assert coverage["coverageTint"]=="#ef1234" and coverage["draftLayer"] and coverage["storageType"]=="coverage8"
    key(Qt.Key_Z);assert layer()["coverageTint"]=="#000000" and "draftLayer" not in layer()
    key(Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier);assert layer()==coverage
    assert window.addBinary();QTest.qWait(100);open_props();fill("soulLayerPropertyTint","#123456");click("soulLayerPropertiesApply");assert layer()["storageType"]=="coverage1" and layer()["coverageTint"]=="#123456"
    assert window.addHalftone();QTest.qWait(120);open_props();fill("soulLayerPropertyHalftoneSpacing","12");fill("soulLayerPropertyHalftoneAngle","30");click("soulLayerPropertyHalftoneShape");click("soulLayerPropertyHalftoneShapeOption_1");click("soulLayerPropertiesApply")
    tone=layer();assert tone["halftoneRecipe"]["spacing"]==12 and tone["halftoneRecipe"]["angle"]==30 and tone["halftoneRecipe"]["shape"]=="square",(tone,state()["notice"],find("soulLayerPropertiesApply").isVisible())
    assert window.addAdjustment();QTest.qWait(100);open_props();fill("soulLayerPropertyHue","120");click("soulLayerPropertyDraft");click("soulLayerPropertiesApply")
    adjust=layer();assert adjust["storageType"]=="adjustment" and adjust["adjustment"]["hue"]==120 and adjust["draftLayer"] is True
    with tempfile.TemporaryDirectory() as data:
        env=dict(os.environ,XDG_DATA_HOME=data);script=Path(__file__).resolve().parents[2]/"scripts/soul/canvas_archive.py"
        def call(req):return json.loads(subprocess.run([sys.executable,"-B",str(script)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True).stdout)
        snap=json.loads(window.snapshot());saved=call({"operation":"save","source":None,"document":snap})["entry"]
        cold=call({"operation":"open","ref":saved["ref"]})["entry"]
        assert cold["document"]==snap and window.reopen(json.dumps(cold))
        assert layer()==adjust and px(bytes_export(),60,60)==(0,0,0,0)
    assert window.clipDraftFixture();QTest.qWait(100);open_props();click("soulLayerPropertyDraft");click("soulLayerPropertiesApply")
    assert window.clippedTop();QTest.qWait(100)
    assert px(wait("editorBytes",lambda:window.editor()),60,60)==(0,0,255,255)
    assert px(bytes_export(),60,60)==(0,0,0,0) and px(bytes_export(),15,15)==(255,0,0,255)
    # Folder exact target and atomic rename/opacity; no selection change.
    assert window.addFolder();QTest.qWait(100);fid=state()["selectedFolder"]
    assert window.select(state()["layers"][0]["id"]);QTest.qWait(100);f0=state()
    click("soulFolderGear_"+fid);assert find("soulLayerPropertyName").isVisible() and not find("soulLayerPropertyDraft").isVisible()
    fill("soulLayerPropertyName","Other folder");fill("soulLayerPropertyOpacity","65");click("soulLayerPropertiesApply")
    assert state()["folders"][-1]["name"]=="Other folder" and state()["folders"][-1]["opacity"]==65 and state()["selected"]==f0["selected"]
    key(Qt.Key_Z);assert state()["folders"]==f0["folders"]
    key(Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier);assert state()["folders"][-1]["opacity"]==65
    print("SOUL_LAYER_PROPERTIES_NATIVE_PASS actual gear, Cancel, atomic properties, Draft editor/export/video, coverage tint, halftone and adjustment type values, Undo/Redo, lock refusal, cold archive")
