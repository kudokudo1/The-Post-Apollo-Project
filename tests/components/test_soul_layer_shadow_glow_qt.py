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
    def type_field(name,value):
        click(name);QTest.keyClick(window,Qt.Key_A,Qt.ControlModifier)
        for char in value:QCoreApplication.sendEvent(window,QKeyEvent(QEvent.KeyPress,ord(char.upper()),Qt.NoModifier,char))
    def ready():
        for _ in range(100):
            if window.property("sampleReady"):break
            QTest.qWait(50)
        assert window.property("sampleReady"),find("outlineFullLayerContent").property("styleFailure")
    def grab(name):
        QTest.qWait(350);result=find(name).grabToImage();QTest.qWait(180);im=result.image();assert not im.isNull();return im
    def open_soft():
        click("soulPane6LowerButton_5");click("soulLayerStyleSoftTab")
    open_soft();click("soulLayerStyleGlowEnabled")
    type_field("soulLayerStyleGlowColor","#ff00ff");type_field("soulLayerStyleGlowSize","10")
    click("soulLayerStyleApply");ready()
    glow_only=grab("outlineFullLayerContent")
    a=glow_only.pixelColor(512,10)
    assert a.alpha()>0 and a.red()>245 and a.blue()>245 and a.green()<5,a.getRgb()
    assert glow_only.pixelColor(512,20).red()>245
    # Keep glow, independently enable a real displaced, blue shadow.
    open_soft();click("soulLayerStyleShadowEnabled")
    for name,value in (("soulLayerStyleShadowColor","#0000ff"),("soulLayerStyleShadowSize","8"),("soulLayerStyleShadowX","12"),("soulLayerStyleShadowY","8"),("soulLayerStyleShadowOpacity","80")):type_field(name,value)
    click("soulLayerStyleApply");ready()
    layer=window.property("liveLayer").toVariant()
    assert layer["content"]==original and layer["layerStyle"]["version"]==3
    assert layer["layerStyle"]["dropShadow"]=={"enabled":True,"color":"#0000ff","opacity":80,"size":8,"offsetX":12,"offsetY":8}
    assert layer["layerStyle"]["outerGlow"]["enabled"]
    full=grab("outlineFullLayerContent");raw=grab("outlineRawLayerContent")
    assert full.pixelColor(512,10)==a
    b=full.pixelColor(536,32)
    assert b.alpha()>glow_only.pixelColor(536,32).alpha()+10 and b.blue()>b.red()+20,b.getRgb()
    assert full.pixelColor(512,20)==raw.pixelColor(512,20)
    assert raw.pixelColor(512,10).alpha()==raw.pixelColor(536,32).alpha()==0
    # Actual full frame and exported tiles must agree in premultiplied bytes,
    # allowing only single-byte color rounding during Qt's image readback.
    assert window.exportTiles()
    for _ in range(200):
        if window.property("done") or window.property("error"):break
        QTest.qWait(50)
    assert window.property("done") and not window.property("error"),window.property("error")
    for tile in window.property("exported").toVariant():
        data=base64.b64decode(tile["rgba"]);w=tile["width"]
        for y in range(tile["height"]):
            for x in range(w):
                expected=full.pixelColor(tile["x"]+x,y).getRgb()
                got=tuple(data[(y*w+x)*4:(y*w+x)*4+4])
                assert abs(got[3]-expected[3])<=1 and all(abs(round(got[c]*got[3]/255)-round(expected[c]*expected[3]/255))<=1 for c in range(3)),(tile["x"]+x,y,expected,got)
    view=find("soulWorkspaceViewport");view.forceActiveFocus()
    QTest.keyClick(window,Qt.Key_Z,Qt.ControlModifier);QTest.qWait(250);ready()
    assert not window.property("liveLayer").toVariant()["layerStyle"]["dropShadow"]["enabled"]
    assert grab("outlineFullLayerContent").pixelColor(536,32)==glow_only.pixelColor(536,32)
    QTest.keyClick(window,Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier);QTest.qWait(250);ready()
    assert grab("outlineFullLayerContent").pixelColor(536,32)==b
    open_soft();click("soulLayerStyleGlowEnabled");click("soulLayerStyleCancel")
    assert window.property("liveLayer").toVariant()["layerStyle"]["outerGlow"]["enabled"]
    # Short window preserves fixed actions and routes wheel in the real form.
    open_soft();window.resize(1120,265);QTest.qWait(250)
    form=find("soulLayerStyleFormScroll");bar=find("soulLayerStyleScrollbar")
    assert form.property("contentHeight")>form.height() and bar.isVisible()
    button=find("soulLayerStyleShadowEnabled");p=button.mapToScene(QPointF(button.width()/2,button.height()/2))
    from PySide6.QtGui import QWheelEvent
    from PySide6.QtCore import QPoint
    wheel=QWheelEvent(p,QPointF(window.mapToGlobal(p.toPoint())),QPoint(),QPoint(0,-120),Qt.NoButton,Qt.NoModifier,Qt.NoScrollPhase,False)
    QCoreApplication.sendEvent(window,wheel);QTest.qWait(150)
    assert form.property("contentY")>0
    apply=find("soulLayerStyleApply");pt=apply.mapToScene(QPointF(apply.width()/2,apply.height()/2))
    assert 0<=pt.y()<window.height(),pt
    click("soulLayerStyleCancel")
    print("SOUL_LAYER_SHADOW_GLOW_NATIVE_PASS independent actual controls, finite-support soft alpha, offset shadow, raw untouched, every export seam pixel, exact undo/redo, compact scroll")
