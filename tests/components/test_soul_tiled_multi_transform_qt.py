"""Actual P6 transfer and combine bottom row."""
import os,tempfile,json,sys,base64
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QEvent,Qt,QCoreApplication,QObject,Slot
from PySide6.QtGui import QGuiApplication,QKeyEvent
from PySide6.QtQuick import QQuickWindow
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest
app=QGuiApplication([]);engine=QQmlApplicationEngine()
class ArchiveTransport(QObject):
    def __init__(self):
        super().__init__();self.requests=[]
    @Slot(str,QObject)
    def submit(self,value,process):
        self.requests.append((value,process))
transport=ArchiveTransport();engine.rootContext().setContextProperty("fixtureTransport",transport)
with tempfile.TemporaryDirectory() as d:
    os.environ["XDG_DATA_HOME"]=d+"/data"
    sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"scripts/soul"))
    import canvas_archive as owner
    from rgba_tile_store import RgbaStore
    # Bare Qt only lacks the unused Quickshell external process boundary.
    # No renderer, document, keyboard or TextInput replacement.
    q=Path(d)/"Quickshell";q.mkdir();(q/"qmldir").write_text("module Quickshell\nsingleton Quickshell 1.0 Quickshell.qml\n")
    (q/"Quickshell.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject {function shellPath(p){return p}}\n")
    io=q/"Io";io.mkdir();(io/"qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nStdioCollector 1.0 StdioCollector.qml\nSplitParser 1.0 SplitParser.qml\n")
    (io/"Process.qml").write_text("import QtQuick\nQtObject{property bool running:false;property bool stdinEnabled:false;property var command;property var stdout;signal started();signal exited(int code);onRunningChanged:if(running){if(command?.[2]?.endsWith(\"canvas_archive.py\"))Qt.callLater(()=>started());else throw 'unexpected process';}function write(v){fixtureTransport.submit(v,this)}function finish(v){stdout.text=v;running=false;exited(0)}}\n")
    (io/"StdioCollector.qml").write_text("import QtQuick\nQtObject{property string text:''}\n")
    (io/"SplitParser.qml").write_text("import QtQuick\nQtObject{signal read(string line)}\n")
    # CPU location service is not exercised; keep it explicitly unavailable.
    location=Path(d)/"qs"/"services"/"location";location.mkdir(parents=True)
    (location/"qmldir").write_text("module qs.services.location\nsingleton PlaceRegistry 1.0 PlaceRegistry.qml\n")
    (location/"PlaceRegistry.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject{readonly property string storageState:'unavailable';readonly property var effectivePlace:null}\n")
    engine.addImportPath(d)
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_tiled_multi_transform_harness.qml").resolve())))
    assert engine.rootObjects();window=engine.rootObjects()[0];QTest.qWait(250)
    def find(name):
        items=[window.contentItem()]
        while items:
            i=items.pop()
            if i.objectName()==name:return i
            items.extend(i.childItems())
        raise AssertionError(name)



    def state():return json.loads(window.state())
    view=find("soulWorkspaceViewport");view.forceActiveFocus()
    def patch(x,y,color):
        return owner.run({"operation":"patch-rgba-tiled","basis":None,"width":2480,"height":3508,"rect":[x,y,4,4],"rgba":base64.b64encode(bytes(color)*16).decode()})
    a,b=patch(300,400,(44,55,66,109)),patch(500,600,(90,12,231,161))
    assert window.prep(json.dumps(a["mark"]),json.dumps(b["mark"]),json.dumps(a["assetSources"]|b["assetSources"]));QTest.qWait(300)
    before=state()
    def key(k,mods=Qt.ControlModifier):QTest.keyClick(window,k,mods);QTest.qWait(50)
    def packet():
        for _ in range(100):
            if transport.requests:break
            QTest.qWait(50)
        assert transport.requests,"native archive Process request timeout";raw,process=transport.requests.pop(0);value=json.loads(raw);assert value["operation"]=="stage-rgba-affine",value["operation"];return raw,process
    def result(p):
        return owner.framed_result(p[0].encode())
    def accept(p,v):p[1].finish(json.dumps(v));QTest.qWait(50);return bool(state()["draft"] and state()["draft"]["ready"])
    def mark(v,id):return next(l["content"][0] for l in v["layers"] if l["id"]==id)
    def pixel(m,x,y):
        store=RgbaStore(owner.asset_folder(owner.folder(False),False));manifest=store.manifest(m,False);i=y//256*10+x//256
        with store.tile(manifest,i) as im:return im.getpixel((x%256,y%256))
    key(Qt.Key_T);assert state()["draft"]["tiled"],state()
    assert window.pose(100,100)
    p=packet();assert not state()["draft"]["ready"] and state()["layers"]==before["layers"]
    key(Qt.Key_Return,Qt.NoModifier);assert state()["layers"]==before["layers"]
    v=result(p);assert v["ok"],v
    assert window.pose(120,100);assert not accept(p,v) and state()["layers"]==before["layers"]
    p=packet();v=result(p);assert v["ok"] and accept(p,v) and state()["draft"]["ready"]
    preview=json.loads(window.preview())
    assert state()["layers"]==before["layers"] and pixel(mark(preview,"layer-2"),420,500)==(44,55,66,109)
    assert pixel(mark(preview,"layer-3"),620,700)==(90,12,231,161)
    for id,x,y,expected in (("layer-2",420,500,(44,55,66,109)),("layer-3",620,700,(90,12,231,161))):
        assert window.sample(id,x,y)
        for _ in range(100):
            if window.property("sampleBytes"):break
            QTest.qWait(50)
        actual=json.loads(window.property("sampleBytes"))[:4]
        assert all(abs(c-e)<=2 for c,e in zip(actual,expected)),(id,actual,expected)
    key(Qt.Key_Escape,Qt.NoModifier);assert state()["draft"] is None and state()["layers"]==before["layers"]
    key(Qt.Key_T);assert window.pose(100,100);p=packet();v=result(p);assert accept(p,v)
    key(Qt.Key_Return,Qt.NoModifier);after=state()
    assert after["draft"] is None and after["layers"]!=before["layers"] and after["layers"][0]==before["layers"][0]
    assert pixel(mark(after,"layer-2"),400,500)==(44,55,66,109)
    assert pixel(mark(after,"layer-3"),600,700)==(90,12,231,161)
    assert pixel(mark(after,"layer-2"),300,400)==(0,0,0,0)
    key(Qt.Key_Z);assert state()["layers"]==before["layers"] and state()["region"]==before["region"]
    key(Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier);assert state()["layers"]==after["layers"] and state()["region"]==after["region"]
    snapshot=json.loads(window.snapshot());saved=owner.run({"operation":"save","source":None,"document":snapshot})
    assert saved["ok"];opened=owner.run({"operation":"open","ref":saved["entry"]["ref"]})
    assert opened["entry"]["document"]==snapshot
    assert window.reopen(json.dumps(opened["entry"]),json.dumps(opened["assetSources"])) 
    assert pixel(mark(state(),"layer-2"),400,500)==(44,55,66,109)
    assert pixel(mark(state(),"layer-3"),600,700)==(90,12,231,161)
    print("SOUL_TILED_MULTI_TRANSFORM_NATIVE_PASS")
