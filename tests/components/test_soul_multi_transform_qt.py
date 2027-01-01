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
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_multi_transform_harness.qml").resolve())))
    assert engine.rootObjects();window=engine.rootObjects()[0];QTest.qWait(250)
    def find(name):
        items=[window.contentItem()]
        while items:
            i=items.pop()
            if i.objectName()==name:return i
            items.extend(i.childItems())
        raise AssertionError(name)



    def state():return json.loads(window.state())
    view=find("soulWorkspaceViewport")
    view.forceActiveFocus()
    assert window.prep()
    def key(k,mods=Qt.ControlModifier):QTest.keyClick(window,k,mods);QTest.qWait(50)
    def wait_draft():
        for _ in range(100):
            if state()["draft"]:break
            QTest.qWait(50)
        assert state()["draft"]["multi"],state()
    def pixel(layer,preview,x,y,expected):
        assert window.sampleLayer(layer,preview)
        for _ in range(100):
            if window.property("sample") is not None:break
            QTest.qWait(50)
        actual=json.loads(window.pixel(x,y))
        assert all(abs(a-b)<=1 for a,b in zip(actual,expected)),(layer,preview,x,y,actual,expected)
    def drag(points):
        pts=[window.point(x,y).toPoint() for x,y in points]
        QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,pts[0])
        for pt in pts[1:]:QTest.mouseMove(window,pt,40)
        QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,pts[-1]);QTest.qWait(120)
    key(Qt.Key_M,Qt.NoModifier);drag([(16,16),(39,16),(39,29),(16,29),(16,16)])
    before=state();assert before["region"] and len(before["selected"])==2,before
    key(Qt.Key_T);wait_draft()
    drag([(25,23),(35,28),(45,33)])
    assert state()["draft"]["dx"]==20,state()
    assert not window.invalid()
    assert state()["layers"]==before["layers"]
    pixel("layer-2",True,41,31,[255,0,0,255]);pixel("layer-2",True,21,21,[0,0,0,0])
    pixel("layer-3",True,51,31,[0,0,255,128]);pixel("layer-2",True,6,6,[0,255,0,255])
    key(Qt.Key_Escape,Qt.NoModifier)
    assert state()["draft"] is None and state()["layers"]==before["layers"] and state()["region"]==before["region"]
    key(Qt.Key_T);wait_draft();assert window.rotate()
    key(Qt.Key_Return,Qt.NoModifier)
    after=state();assert after["draft"] is None and after["layers"]!=before["layers"]
    assert [l["id"] for l in before["layers"]]==[l["id"] for l in after["layers"]]
    assert after["layers"][0]==before["layers"][0]
    assert after["region"]!=before["region"]
    # Same shared pivot rotates layer-2 red and layer-3 blue to different
    # locations; evaluate actual isolated pixels, not only history records.
    pixel("layer-2",False,39,26,[255,0,0,255])
    pixel("layer-3",False,39,36,[0,0,255,128])
    pixel("layer-2",False,6,6,[0,255,0,255])
    key(Qt.Key_Z);assert state()["layers"]==before["layers"] and state()["region"]==before["region"]
    key(Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier);assert state()["layers"]==after["layers"] and state()["region"]==after["region"]
    assert window.lock(True)
    locked=state();key(Qt.Key_T);QTest.qWait(300)
    assert state()["draft"] is None and state()["layers"]==locked["layers"] and "UNLOCKED" in state()["notice"]
    print("SOUL_MULTI_TRANSFORM_NATIVE_PASS")
