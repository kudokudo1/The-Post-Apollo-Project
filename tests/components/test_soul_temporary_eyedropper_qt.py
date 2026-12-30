"""Actual temporary I key, native pointer sampling, persistent button and native text focus."""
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
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_temporary_eyedropper_harness.qml").resolve())))
    assert engine.rootObjects();window=engine.rootObjects()[0];QTest.qWait(250)
    def find(name):
        items=[window.contentItem()]
        while items:
            i=items.pop()
            if i.objectName()==name:return i
            items.extend(i.childItems())
        raise AssertionError(name)

    def state():return json.loads(window.state())
    from PySide6.QtCore import QPointF
    def click(name):
        i=find(name);p=i.mapToScene(QPointF(i.width()/2,i.height()/2)).toPoint()
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(100)
    def pick(x,y):
        p=window.point(x,y).toPoint()
        assert 0<=p.x()<window.width() and 0<=p.y()<window.height()
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(300)
        for _ in range(40):
            if not find("soulWorkspaceViewport").property("sampleBinding"):break
            QTest.qWait(30)
    view=find("soulWorkspaceViewport");view.forceActiveFocus();QTest.qWait(100)
    assert window.prep()
    QTest.keyClick(window,Qt.Key_P);QTest.keyClick(window,Qt.Key_I);QTest.qWait(80)
    assert state()["tool"]=="3:7" and state()["temp"]
    pick(35,25);assert state()["tool"]=="1:1" and state()["hex"].lower()=="#ff0000" and state()["thickness"]==37,state()
    QTest.keyClick(window,Qt.Key_I);QTest.qWait(100);pick(75,75)
    assert state()["tool"]=="1:1" and state()["alpha"]==0 and state()["marks"]==1,state()
    QTest.keyClick(window,Qt.Key_I);QTest.qWait(80)
    assert state()["temp"]
    click("soulPaneOneSection_4_button_8")
    assert state()["tool"]=="3:7" and not state()["temp"],state()
    pick(35,25);assert state()["tool"]=="3:7" and state()["hex"].lower()=="#ff0000"
    pick(75,75);assert state()["tool"]=="3:7" and state()["alpha"]==0
    view.forceActiveFocus();QTest.keyClick(window,Qt.Key_B);assert state()["tool"]=="1:2"
    assert window.rebind();QTest.keyClick(window,Qt.Key_I);assert state()["tool"]=="1:2"
    QTest.keyClick(window,Qt.Key_Q);assert state()["temp"];pick(35,25)
    assert state()["tool"]=="1:2" and state()["hex"].lower()=="#ff0000" and window.reset()
    text=find("eyedropperText");text.forceActiveFocus();QTest.keyClick(window,Qt.Key_I)
    assert text.property("text")=="i" and state()["tool"]=="1:2"
    print("SOUL_TEMPORARY_EYEDROPPER_NATIVE_PASS I, actual pixels/alpha and prior settings, persistent button, rebind/reset, text focus")
