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
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_layer_outline_harness.qml").resolve())))
    assert engine.rootObjects();window=engine.rootObjects()[0];QTest.qWait(250)
    def find(name):
        items=[window.contentItem()]
        while items:
            i=items.pop()
            if i.objectName()==name:return i
            items.extend(i.childItems())
        raise AssertionError(name)



    from PySide6.QtCore import QPointF
    import base64
    def click(name):
        i=find(name);assert i.isVisible(),name;p=i.mapToScene(QPointF(i.width()/2,i.height()/2)).toPoint()
        assert 0<=p.x()<window.width() and 0<=p.y()<window.height(),(name,p)
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(120)
    assert window.prep();QTest.qWait(400)
    original=window.property("liveLayer").toVariant()["content"]
    click("soulPane6LowerButton_5");click("soulLayerStyleOutlineEnabled")
    for name,value in (("soulLayerStyleOutlineColor","#00ff00"),("soulLayerStyleOutlineSize","9"),("soulLayerStyleOutlineOpacity","70")):
        click(name);QTest.keyClick(window,Qt.Key_A,Qt.ControlModifier)
        for char in value:QCoreApplication.sendEvent(window,QKeyEvent(QEvent.KeyPress,ord(char.upper()),Qt.NoModifier,char))
    click("soulLayerStyleApply")
    layer=window.property("liveLayer").toVariant()
    assert layer["content"]==original and layer["layerStyle"]["version"]==2
    assert layer["layerStyle"]["outline"]=={"enabled":True,"color":"#00ff00","opacity":70,"size":9}
    for _ in range(100):
        if window.property("sampleReady"):break
        QTest.qWait(50)
    assert window.property("sampleReady"),[find(n).property("styleFailure") for n in ("outlineFullLayerContent","outlinePanLayerContent","outlineZoomLayerContent")]
    def grab(name):
        result=find(name).grabToImage();QTest.qWait(200);im=result.image();assert not im.isNull();return im
    full=grab("outlineFullLayerContent");raw=grab("outlineRawLayerContent")
    ring=full.pixelColor(512,9);interior=full.pixelColor(512,20)
    assert ring.green()>245 and ring.red()<5 and 170<=ring.alpha()<=185,ring.getRgb()
    assert interior.red()>245 and interior.alpha()>250,interior.getRgb()
    assert raw.pixelColor(512,9).alpha()==0 and raw.pixelColor(512,20)==interior
    assert full.pixelColor(512,2).alpha()==0
    pan=grab("outlinePanLayerContent");zoom=grab("outlineZoomLayerContent")
    assert pan.pixelColor(20,9)==ring
    assert zoom.pixelColor(40,18).green()>245 and abs(zoom.pixelColor(40,18).alpha()-ring.alpha())<=2
    # Actual export uses 512,512,6 tiles; compare every pixel of the
    # stitched tiles with actual full renderer, including 511/512 and 1023/1024.
    assert window.exportTiles()
    for _ in range(200):
        if window.property("done") or window.property("error"):break
        QTest.qWait(50)
    assert window.property("done") and not window.property("error"),window.property("error")
    tiles=window.property("exported").toVariant()
    assert [t["width"] for t in tiles]==[512,512,6],tiles and [t["width"] for t in tiles]
    for tile in tiles:
        data=base64.b64decode(tile["rgba"]);w=tile["width"]
        for y in range(tile["height"]):
            for x in range(w):
                expected=full.pixelColor(tile["x"]+x,y).getRgb()
                got=tuple(data[(y*w+x)*4:(y*w+x)*4+4])
                assert abs(got[3]-expected[3])<=1 and (not got[3] or max(abs(a-b) for a,b in zip(got,expected))<=3),(x+tile["x"],y,expected,got)
    view=find("soulWorkspaceViewport");view.forceActiveFocus()
    QTest.keyClick(window,Qt.Key_Z,Qt.ControlModifier);QTest.qWait(300)
    assert "layerStyle" not in window.property("liveLayer").toVariant()
    QTest.keyClick(window,Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier);QTest.qWait(300)
    assert window.property("liveLayer").toVariant()["layerStyle"]==layer["layerStyle"]
    # Actual raster owner creates persistent pixel marks; this exercises the
    # separate native 1:1 source and scaled view path, not only vector marks.
    assert window.prepRaster()
    for _ in range(150):
        if not window.property("rasterBusy"):break
        QTest.qWait(50)
    raster=window.property("liveLayer").toVariant()
    assert raster["storageType"]=="raster" and raster["content"] and not window.property("rasterBusy"),raster
    click("soulPane6LowerButton_5");click("soulLayerStyleOutlineEnabled")
    for name,value in (("soulLayerStyleOutlineColor","#00ff00"),("soulLayerStyleOutlineSize","9"),("soulLayerStyleOutlineOpacity","70")):
        click(name);QTest.keyClick(window,Qt.Key_A,Qt.ControlModifier)
        for char in value:QCoreApplication.sendEvent(window,QKeyEvent(QEvent.KeyPress,ord(char.upper()),Qt.NoModifier,char))
    click("soulLayerStyleApply")
    for _ in range(100):
        if window.property("sampleReady"):break
        QTest.qWait(50)
    assert window.property("sampleReady")
    rasterFull=grab("outlineFullLayerContent")
    rasterRaw=grab("outlineRawLayerContent")
    assert rasterRaw.pixelColor(512,9).alpha()==0 and rasterFull.pixelColor(512,9).green()>245
    assert rasterFull.pixelColor(512,20)==rasterRaw.pixelColor(512,20)
    assert window.property("liveLayer").toVariant()["content"]==raster["content"]
    assert window.exportTiles()
    for _ in range(200):
        if window.property("done") or window.property("error"):break
        QTest.qWait(50)
    assert window.property("done") and not window.property("error"),window.property("error")
    for tile in window.property("exported").toVariant():
        data=base64.b64decode(tile["rgba"]);w=tile["width"]
        for x in (0,w-1):
            for y in range(tile["height"]):
                expected=rasterFull.pixelColor(tile["x"]+x,y).getRgb()
                got=tuple(data[(y*w+x)*4:(y*w+x)*4+4])
                assert abs(got[3]-expected[3])<=1 and (not got[3] or max(abs(a-b) for a,b in zip(got,expected))<=3),(x+tile["x"],y,expected,got)
    print("SOUL_LAYER_OUTLINE_NATIVE_PASS actual P6 controls, true ring alpha, interior raw unchanged, panning, zoom, vector/raster export seam pixels, undo/redo")
