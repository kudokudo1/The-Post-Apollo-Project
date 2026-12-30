"""Native local focus routing after open, idle selector, header fallback and text."""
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
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_shortcut_focus_harness.qml").resolve())))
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
    assert view.hasActiveFocus(),"auto-open work area did not focus"
    for key,tool in [(Qt.Key_P,"1:1"),(Qt.Key_B,"1:2"),(Qt.Key_B,"1:5"),(Qt.Key_E,"1:3"),(Qt.Key_G,"2:3"),(Qt.Key_V,"2:2"),(Qt.Key_T,"3:2"),(Qt.Key_U,"3:1"),(Qt.Key_U,"3:4"),(Qt.Key_W,"2:1"),(Qt.Key_M,"2:0"),(Qt.Key_H,"3:6")]:
        QTest.keyClick(window,key);QTest.qWait(25);assert state()["tool"]==tool,(key,state())
    # Clicking an actual idle fader must not make ordinary shortcuts inert.
    from PySide6.QtCore import QPointF
    fader=find("soulStrokeFader_thickness")
    fader.forceActiveFocus();QTest.qWait(50)
    assert fader.hasActiveFocus()
    QTest.keyClick(window,Qt.Key_P);assert state()["tool"]=="1:1"
    # Full-window header fallback is intentionally scoped to this window.
    find("soulTestHeader").forceActiveFocus();QTest.keyClick(window,Qt.Key_B);assert state()["tool"]=="1:2"
    window.setHelp(True);QTest.qWait(50)
    QTest.keyClick(window,Qt.Key_P);assert state()["tool"]=="1:2"
    window.setHelp(False);QTest.qWait(80)
    assert view.hasActiveFocus()
    QTest.keyClick(window,Qt.Key_P);assert state()["tool"]=="1:1"
    text=find("eyedropperText");text.forceActiveFocus()
    for key in [Qt.Key_P,Qt.Key_B,Qt.Key_I,Qt.Key_H,Qt.Key_W]:QTest.keyClick(window,key)
    assert text.property("text")=="pbihw" and state()["tool"]=="1:1"
    print("SOUL_SHORTCUT_FOCUS_NATIVE_PASS opening focus, actual tool defaults/cycles, idle fader, header, overlay recovery, text")
