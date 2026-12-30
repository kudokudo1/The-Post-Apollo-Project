"""Actual Pane6 explicit Vector layer, path drawing, refusal and cold archive."""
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
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_vector_layer_harness.qml").resolve())))
    assert engine.rootObjects();window=engine.rootObjects()[0];QTest.qWait(250)
    def find(name):
        items=[window.contentItem()]
        while items:
            i=items.pop()
            if i.objectName()==name:return i
            items.extend(i.childItems())
        raise AssertionError(name)



    from PySide6.QtCore import QPointF
    def state():return json.loads(window.state())
    ctrl=Qt.ControlModifier
    view=find("soulWorkspaceViewport")
    assert view.hasActiveFocus() and window.prep()
    def key(key,mods=ctrl):QTest.keyClick(window,key,mods);QTest.qWait(50)
    def wait_merge():
        for _ in range(100):
            if not view.property("mergeJob") and not view.property("sampleBinding"):break
            QTest.qWait(50)
        assert not view.property("mergeJob") and not view.property("sampleBinding"),state()
    def pick(x,y):
        p=window.point(x,y).toPoint();QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(300)
        for _ in range(40):
            if not view.property("sampleBinding"):break
            QTest.qWait(50)
        return state()["hex"]

    def click_slot(n):
        item=find("soulPane6SecondRight_"+str(n))
        rail=find("soulPane6LowerViewport")
        rail.setProperty("contentY",max(0,rail.property("contentHeight")-rail.height()))
        QTest.qWait(120)
        assert item.isVisible(),(n,item.width(),item.height(),rail.height(),rail.property("contentHeight"))
        p=item.mapToScene(QPointF(item.width()/2,item.height()/2)).toPoint()
        assert 0<=p.x()<window.width() and 0<=p.y()<window.height(),p
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(60)

    click_slot(2)
    assert state()["selected"]=="layer-2" and state()["layers"][1]["storageType"]=="vector" and not state()["layers"][1]["content"]
    key(Qt.Key_Z);assert len(state()["layers"])==1
    key(Qt.Key_Z,ctrl|Qt.ShiftModifier);assert state()["layers"][1]["storageType"]=="vector"
    key(Qt.Key_P,Qt.NoModifier)
    start,end=window.point(25,25).toPoint(),window.point(55,35).toPoint()
    QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,start);QTest.mouseMove(window,end,50);QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,end);QTest.qWait(80)
    layer=state()["layers"][1];assert layer["storageType"]=="vector" and len(layer["content"])==1 and layer["content"][0]["kind"]=="stroke"
    assert not window.fill() and state()["layers"][1]==layer
    assert window.pixel()
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,end);QTest.qWait(100)
    assert state()["layers"][1]==layer and "RASTER" in state()["notice"]
    key(Qt.Key_Z);assert state()["layers"][1]["storageType"]=="vector" and not state()["layers"][1]["content"]
    key(Qt.Key_Z,ctrl|Qt.ShiftModifier);assert state()["layers"][1]==layer
    import tempfile,subprocess,sys
    with tempfile.TemporaryDirectory() as data:
        env=dict(os.environ,XDG_DATA_HOME=data);script=Path(__file__).resolve().parents[2]/"scripts/soul/canvas_archive.py"
        def call(request):return json.loads(subprocess.run([sys.executable,"-B",str(script)],input=json.dumps(request)+"\n",text=True,capture_output=True,env=env,check=True).stdout)
        snap=json.loads(window.snapshot())
        entry=call({"operation":"save","source":None,"document":snap})["entry"]
        cold=call({"operation":"open","ref":entry["ref"]})["entry"]
        assert cold["document"]==snap and window.reopen(json.dumps(cold))
        assert state()["layers"][1]==layer
    print("SOUL_VECTOR_LAYER_NATIVE_PASS actual slot2, explicit type, paths, refusal, Undo/Redo and exact cold archive reopened")
