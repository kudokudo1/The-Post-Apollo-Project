"""Actual chart shortcut cycles, sizing and contextual variants."""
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
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_chart_hotkeys_harness.qml").resolve())))
    assert engine.rootObjects();window=engine.rootObjects()[0];QTest.qWait(250)
    def find(name):
        items=[window.contentItem()]
        while items:
            i=items.pop()
            if i.objectName()==name:return i
            items.extend(i.childItems())
        raise AssertionError(name)



    def state():return json.loads(window.state())
    def key(k,mods=Qt.NoModifier):QTest.keyClick(window,k,mods);QTest.qWait(50)
    view=find("soulWorkspaceViewport")
    assert view.hasActiveFocus()
    key(Qt.Key_P);assert state()["tool"]=="1:1"
    key(Qt.Key_P);assert state()["tool"]=="1:0" and state()["thickness"]==10
    key(Qt.Key_BracketLeft);assert state()["thickness"]==7
    key(Qt.Key_P);assert state()["tool"]=="1:1" and state()["thickness"]==10
    key(Qt.Key_BracketRight);assert state()["thickness"]==12
    key(Qt.Key_Period);assert state()["tool"]=="1:0" and state()["thickness"]==7
    key(Qt.Key_Comma);assert state()["tool"]=="1:1" and state()["thickness"]==12
    key(Qt.Key_D);assert state()["tool"]=="3:0"
    key(Qt.Key_T);assert state()["tool"]=="3:2"
    key(Qt.Key_T);assert state()["tool"]=="3:3"
    key(Qt.Key_T);assert state()["tool"]=="3:2"
    key(Qt.Key_U);assert state()["tool"]=="3:1" and state()["figure"]=="line"
    key(Qt.Key_Period);assert state()["figure"]=="curve"
    key(Qt.Key_Comma);assert state()["figure"]=="line"
    key(Qt.Key_B);key(Qt.Key_B);assert state()["tool"]=="1:5" and state()["stamp"]=="star"
    key(Qt.Key_Period);assert state()["stamp"]=="cross"
    key(Qt.Key_Comma);assert state()["stamp"]=="star"
    assert window.pixel()
    key(Qt.Key_BracketRight);key(Qt.Key_BracketRight);key(Qt.Key_BracketRight);assert state()["thickness"]==3
    key(Qt.Key_BracketLeft);key(Qt.Key_BracketLeft);key(Qt.Key_BracketLeft);assert state()["thickness"]==1
    text=find("eyedropperText");text.forceActiveFocus()
    for k in [Qt.Key_P,Qt.Key_T,Qt.Key_D,Qt.Key_BracketLeft,Qt.Key_BracketRight,Qt.Key_Comma,Qt.Key_Period]:key(k)
    assert text.property("text")=="ptd[],." and state()["tool"]=="pixel"
    print("SOUL_CHART_HOTKEYS_NATIVE_PASS ordered Pencil/Pen and Text/Balloon, D Select, per-tool sizes, pixel cap, actual subtools, text focus")
