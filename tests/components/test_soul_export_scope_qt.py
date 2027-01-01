"""Actual scoped export of selected layer and ordered immutable canvases."""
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
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_export_scope_harness.qml").resolve())))
    assert engine.rootObjects();window=engine.rootObjects()[0];QTest.qWait(250)
    def find(name):
        items=[window.contentItem()]
        while items:
            i=items.pop()
            if i.objectName()==name:return i
            items.extend(i.childItems())
        raise AssertionError(name)



    import base64
    def state():return json.loads(window.state())
    def render(callback,w,h):
        assert callback(),state()
        for _ in range(200):
            QTest.qWait(40)
            if window.property("complete"):break
            assert not window.property("failure"),window.property("failure")
        assert window.property("complete")
        tiles=window.property("tiles");tiles=tiles.toVariant() if hasattr(tiles,"toVariant") else tiles
        assert len(tiles)==((w+511)//512)*((h+511)//512)
        image=bytearray(w*h*4)
        for tile in tiles:
            x,y,tw,th=[tile[k] for k in ("x","y","width","height")];data=base64.b64decode(tile["rgba"])
            assert len(data)==tw*th*4
            for row in range(th):image[((y+row)*w+x)*4:((y+row)*w+x+tw)*4]=data[row*tw*4:(row+1)*tw*4]
        return bytes(image)
    def p(data,w,x,y):return tuple(data[(y*w+x)*4:(y*w+x)*4+4])
    def check(a,b,t=2):assert all(abs(x-y)<=t for x,y in zip(a,b)),(a,b,state())
    def clickrow(id):
        item=find("soulLayerEntry_"+id);point=item.mapToScene(QPointF(item.width()/2,item.height()/2)).toPoint();QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,point);QTest.qWait(100);assert state()["selected"]==id,state()
    assert window.prepare();QTest.qWait(150)
    # Actual P6 selection of lower source: no blue sibling pigment, actual
    # layer opacity and ancestor folder opacity are applied exactly once.
    clickrow("layer-1");assert window.captureSelected();data=render(window.startSingle,64,64)
    check(p(data,64,20,20),(255,0,0,64));assert p(data,64,45,45)==(0,0,0,0)
    clickrow("layer-2");assert window.captureSelected();data=render(window.startSingle,64,64)
    check(p(data,64,20,20),(0,0,255,64));check(p(data,64,45,45),(0,0,255,64));assert p(data,64,60,60)==(0,0,0,0)
    assert window.clip() and window.markMask("layer-1",15,15) and window.markMask("layer-2",30,30)
    assert window.captureSelected() and state()["single"]["clip"]
    data=render(window.startSingle,64,64)
    check(p(data,64,22,22),(0,0,255,32));assert p(data,64,15,15)==(0,0,0,0) and p(data,64,30,30)==(0,0,0,0) and p(data,64,45,45)==(0,0,0,0)
    assert window.showLayer("layer-1",False) and window.captureSelected() and state()["single"]["blank"]
    assert not any(render(window.startSingle,64,64));assert window.showLayer("layer-1",True)
    assert window.newPage() and window.snapshotPages();prior=state()
    assert prior["pages"]==[{"id":prior["second"],"name":"B","w":80,"h":48,"dpi":300},{"id":prior["first"],"name":"A","w":64,"h":64,"dpi":96}],prior
    assert window.mutatePage();b=render(lambda:window.startPage(0),80,48)
    check(p(b,80,20,20),(0,255,0,255));assert p(b,80,0,0)==(0,0,0,0)
    a=render(lambda:window.startPage(1),64,64);assert p(a,64,0,0)==(0,0,0,0);assert p(a,64,22,22)[3]>0
    assert state()["id"]==prior["second"],state() # never switched active document
    assert window.seam();wide=render(window.startSingle,540,64)
    for x in (500,511,512,529):check(p(wide,540,x,20),(0,0,255,255))
    assert p(wide,540,499,20)==(0,0,0,0) and p(wide,540,530,20)==(0,0,0,0)
    print("SOUL_EXPORT_SCOPE_NATIVE_PASS exact selected/folder opacity, mask and clipped alpha without base RGB, ordered immutable page capture")
