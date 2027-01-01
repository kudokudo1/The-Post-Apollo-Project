"""Actual P6 transfer and combine bottom row."""
import os,tempfile,json
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QEvent,Qt,QCoreApplication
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
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_layer_style_harness.qml").resolve())))
    assert engine.rootObjects();window=engine.rootObjects()[0];QTest.qWait(250)
    def find(name):
        items=[window.contentItem()]
        while items:
            i=items.pop()
            if i.objectName()==name:return i
            items.extend(i.childItems())
        raise AssertionError(name)



    from PySide6.QtCore import QPointF,QObject
    from PySide6.QtGui import QColor
    import base64
    def click(name):
        i=find(name);assert i.isVisible(),name
        p=i.mapToScene(QPointF(i.width()/2,i.height()/2)).toPoint()
        assert 0<=p.x()<window.width() and 0<=p.y()<window.height(),(name,p)
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(120)
    assert window.prep();QTest.qWait(400)
    def layer():return window.property("liveLayer").toVariant()
    original=layer()["content"]
    def sample(name,x,y):
        item=find(name);QTest.qWait(500)
        result=item.grabToImage();QTest.qWait(150);image=result.image();assert not image.isNull()
        return image.pixelColor(x,y)
    raw=sample("styleRawLayerContent",30,25)
    assert raw.red()>245 and raw.green()<5 and 120<=raw.alpha()<=135,raw.getRgb()
    button=find("soulPane6LowerButton_5")
    rail=find("soulPane6LowerViewport");rail.setProperty("contentY",0);QTest.qWait(100)
    todo=[button];star=None
    while todo:
        i=todo.pop()
        if i.objectName()=="soulLayerStyleStar":star=i;break
        todo.extend(i.childItems())
    assert star is not None
    grab=star.grabToImage();QTest.qWait(100);image=grab.image()
    assert star.isVisible() and image.pixelColor(image.width()//2,image.height()//2).alpha()>180
    assert image.pixelColor(0,0).alpha()==0
    click("soulPane6LowerButton_5")
    pane=find("soulPane6ModeOne");assert pane.property("layerStyleOpen"),(button.property("available"),button.isVisible())
    click("soulLayerStyleOverlayEnabled")
    # Select exact green using a real color entry, then set overlay to 50%.
    for name,value in (("soulLayerStyleColor","#00ff00"),("soulLayerStyleOpacity","50")):
        click(name);QTest.keyClick(window,Qt.Key_A,Qt.ControlModifier)
        for char in value:QCoreApplication.sendEvent(window,QKeyEvent(QEvent.KeyPress,ord(char.upper()),Qt.NoModifier,char))
    click("soulLayerStyleApply");assert not pane.property("layerStyleOpen")
    assert layer()["content"]==original and layer()["layerStyle"]=={"version":1,"colorOverlay":{"enabled":True,"color":"#00ff00","opacity":50}},layer()
    assert window.property("history").toVariant()["rows"][-1]["label"]=="Layer style"
    styled=sample("styleMiniLayerContent",15,12)
    assert abs(styled.red()-127)<=4 and abs(styled.green()-128)<=4 and abs(styled.alpha()-raw.alpha())<=2,(raw.getRgb(),styled.getRgb())
    assert sample("styleRawLayerContent",30,25)==raw
    # Actual visible board, miniature Navigator and layer nameplate preview
    # each consume the same style-aware renderer.
    def assert_display(name):
        item=find(name);zoom=item.property("zoom")
        assert zoom>0
        x=int(30*zoom-item.property("offsetX"));y=int(25*zoom-item.property("offsetY"))
        assert 0<=x<item.width() and 0<=y<item.height(),(name,x,y,item.width(),item.height())
        ink=sample(name,x,y)
        assert abs(ink.red()-127)<=8 and abs(ink.green()-128)<=8 and ink.alpha()>80,(name,ink.getRgb())
    for name in ("soulSceneArtworkComposite_"+window.property("boardId"),"soulNavigatorLayerContent","soulLayerThumb_layer-1LayerContent"):
        assert_display(name)
    assert sample("styleMiniLayerContent",2,2).alpha()==0
    assert window.exportTile()
    for _ in range(100):
        if window.property("exported"):break
        QTest.qWait(50)
    exported=window.property("exported").toVariant()
    data=base64.b64decode(exported["rgba"]);pixel=tuple(data[(25*120+30)*4:(25*120+30)*4+4])
    assert abs(pixel[0]-127)<=4 and abs(pixel[1]-128)<=4 and abs(pixel[3]-raw.alpha())<=2,pixel
    view=find("soulWorkspaceViewport");view.forceActiveFocus();QTest.keyClick(window,Qt.Key_Z,Qt.ControlModifier);QTest.qWait(150)
    assert "layerStyle" not in layer() and layer()["content"]==original
    assert sample("styleMiniLayerContent",15,12).red()>245
    QTest.keyClick(window,Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier);QTest.qWait(150)
    assert layer()["layerStyle"]["colorOverlay"]["enabled"] and layer()["content"]==original
    click("soulPane6LowerButton_5");click("soulLayerStyleOverlayEnabled");click("soulLayerStyleCancel")
    assert layer()["layerStyle"]["colorOverlay"]["enabled"]
    assert not window.staleStyle()
    assert window.chooseOther();QTest.qWait(100)
    plan=window.partialMergePlan().toVariant()
    assert not plan["ok"] and "STYLED LAYERS" in plan["reason"],plan
    assert window.selectFirst();QTest.qWait(100)
    assert window.lock(True) and not button.property("available")
    assert not window.setStyle({"version":1,"colorOverlay":{"enabled":True,"color":"#ff00ff","opacity":100}})
    print("SOUL_LAYER_STYLE_NATIVE_PASS actual P6 star/dialog, color-atop alpha, raw edit unaffected, preview/export, undo/redo, cancel and lock")

    # Transfer the complete authored effect recipe, not pixels or layer metadata.
    assert window.lock(False)
    recipe={"version":3,"colorOverlay":{"enabled":True,"color":"#00ff00","opacity":50},"outline":{"enabled":True,"color":"#ffffff","opacity":90,"size":2},"dropShadow":{"enabled":True,"color":"#000000","opacity":65,"size":4,"offsetX":2,"offsetY":4},"outerGlow":{"enabled":True,"color":"#ff00ff","opacity":70,"size":3}}
    assert window.setStyle(recipe)
    assert window.paintTarget();QTest.qWait(200)
    source=window.property("allLayers").toVariant()[0]
    target=layer();assert "layerStyle" not in target and source["layerStyle"]==recipe
    def exportPixels():
        assert window.exportTile()
        for _ in range(120):
            if window.property("exported"):break
            QTest.qWait(50)
        return base64.b64decode(window.property("exported").toVariant()["rgba"])
    def color(data,x,y):return tuple(data[(120*y+x)*4:(120*y+x)*4+4])
    before=exportPixels();assert color(before,70,75)==(0,0,255,255)
    # Right-click a NON-selected source; selection remains on target while copying.
    def context(id,cmd):
        r=find("soulLayerEntry_"+id);p=r.mapToScene(QPointF(r.width()/2,r.height()/2)).toPoint()
        QTest.mouseClick(window,Qt.RightButton,Qt.NoModifier,p);QTest.qWait(120);click(cmd+id)
    context("layer-1","soulCopyLayerStyle_")
    assert layer()==target
    click("soulRailTool_layer")
    def menu(name):
        i=find("soulLayer_"+name);v=find("soulLayerScroll")
        y=i.mapToItem(v,QPointF(0,0)).y()+v.property("contentY")
        v.setProperty("contentY",max(0,min(v.property("contentHeight")-v.height(),y-2)));QTest.qWait(120)
        click("soulLayer_"+name)
    menu("style");menu("style-paste");click("soulLayerBack")
    assert layer()==dict(target,layerStyle=recipe),layer()
    assert window.property("allLayers").toVariant()[0]==source
    after=exportPixels();assert all(abs(a-b)<=1 for a,b in zip(color(after,70,75),(0,128,128,255))),color(after,70,75)
    assert after!=before and color(after,70,63)!=color(before,70,63)
    view.forceActiveFocus();QTest.keyClick(window,Qt.Key_Z,Qt.ControlModifier);QTest.qWait(120)
    assert layer()==target and exportPixels()==before
    QTest.keyClick(window,Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier);QTest.qWait(120)
    assert layer()==dict(target,layerStyle=recipe) and exportPixels()==after
    # Re-paste identical style is a no-op, locked target is rejected.
    assert window.lock(True) and window.rejectPasteLocked() and window.lock(False)
    import subprocess,sys
    with tempfile.TemporaryDirectory() as disk:
        env=dict(os.environ,XDG_DATA_HOME=disk);script=Path(__file__).resolve().parents[2]/"scripts/soul/canvas_archive.py"
        def call(req):return json.loads(subprocess.run([sys.executable,"-B",str(script)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True).stdout)
        snap=json.loads(window.snapshot());ref=call({"operation":"save","source":None,"document":snap})["entry"]["ref"]
        cold=call({"operation":"open","ref":ref})["entry"]
        assert cold["document"]==snap and window.reopen(json.dumps(cold));QTest.qWait(250)
        assert exportPixels()==after and layer()["layerStyle"]==recipe
    print("SOUL_LAYER_STYLE_COPY_NATIVE_PASS actual non-selected source context copy and Layer menu paste; exact independent effect recipe, raw target unchanged, rendered pixels, lock, Undo/Redo, archive")
