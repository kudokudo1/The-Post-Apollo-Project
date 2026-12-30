"""Actual QKeyEvent autoRepeat on focused Soul Workspace; native text retains Undo."""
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
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_undo_repeat_harness.qml").resolve())))
    assert engine.rootObjects();window=engine.rootObjects()[0];QTest.qWait(250)
    def find(name):
        items=[window.contentItem()]
        while items:
            i=items.pop()
            if i.objectName()==name:return i
            items.extend(i.childItems())
        raise AssertionError(name)
    def state():return json.loads(window.state())
    ctrl=Qt.KeyboardModifier.ControlModifier;none=Qt.KeyboardModifier.NoModifier
    def repeat(key,mod=ctrl,n=1):
        for _ in range(n):
            # Same auto-repeat flag delivered by actual keyboard backends.
            QCoreApplication.sendEvent(window,QKeyEvent(QEvent.Type.KeyPress,key,mod,"",True,1));QTest.qWait(30)
    view=find("soulWorkspaceViewport");view.forceActiveFocus();QTest.qWait(80)
    assert window.stroke(25) and window.select() and window.stroke(40)
    assert state()["marks"]==2 and state()["region"]>0
    QTest.keyPress(window,Qt.Key_Z,ctrl);QTest.qWait(40);assert state()["marks"]==1 and state()["region"]>0
    repeat(Qt.Key_Z);assert state()["marks"]==1 and state()["region"]==0
    repeat(Qt.Key_Z);assert state()["marks"]==0
    empty=state();repeat(Qt.Key_Z,n=5);assert state()==empty
    QTest.keyRelease(window,Qt.Key_Z,ctrl)
    # Redo follows the same chronological native auto-repeat stream.
    mods=ctrl|Qt.KeyboardModifier.ShiftModifier
    QTest.keyPress(window,Qt.Key_Z,mods);QTest.qWait(40);assert state()["marks"]==1 and state()["region"]==0
    repeat(Qt.Key_Z,mods);assert state()["marks"]==1 and state()["region"]>0
    repeat(Qt.Key_Z,mods);assert state()["marks"]==2 and state()["region"]>0
    full=state();repeat(Qt.Key_Z,mods,n=3);assert state()==full;QTest.keyRelease(window,Qt.Key_Z,mods)
    QTest.keyPress(window,Qt.Key_Z,ctrl);repeat(Qt.Key_Z,n=2);QTest.keyRelease(window,Qt.Key_Z,ctrl);assert state()["marks"]==0
    assert window.rebindRedo()
    before=state();QTest.keyPress(window,Qt.Key_Z,mods);repeat(Qt.Key_Z,mods,n=3);QTest.keyRelease(window,Qt.Key_Z,mods);assert state()==before
    QTest.keyPress(window,Qt.Key_J,ctrl);repeat(Qt.Key_J,n=2);QTest.keyRelease(window,Qt.Key_J,ctrl)
    assert state()["marks"]==2 and state()["region"]>0 and window.resetRedo()
    QTest.keyPress(window,Qt.Key_Z,ctrl);repeat(Qt.Key_Z);QTest.keyRelease(window,Qt.Key_Z,ctrl)
    assert state()["marks"]==1 and state()["region"]==0
    # Shared tool chords remain one press.
    QTest.keyPress(window,Qt.Key_B,none);QTest.qWait(40);assert state()["tool"]=="1:2";repeat(Qt.Key_B,none,n=3);assert state()["tool"]=="1:2";QTest.keyRelease(window,Qt.Key_B,none)
    QTest.keyPress(window,Qt.Key_U,none);QTest.qWait(40);assert state()["tool"]=="3:1";repeat(Qt.Key_U,none,n=3);assert state()["tool"]=="3:1";QTest.keyRelease(window,Qt.Key_U,none)
    # Remap Undo. Old chord, including repeated events, does not undo.
    assert window.stroke(50) and window.rebind()
    prior=state();QTest.keyPress(window,Qt.Key_Z,ctrl);repeat(Qt.Key_Z,n=3);QTest.keyRelease(window,Qt.Key_Z,ctrl);assert state()==prior
    QTest.keyPress(window,Qt.Key_H,ctrl);QTest.qWait(40);assert state()["marks"]==1
    repeat(Qt.Key_H);assert state()["marks"]==0;QTest.keyRelease(window,Qt.Key_H,ctrl);assert window.reset()
    # Text-focused native Ctrl+Z must edit the text history, not Soul artwork.
    assert window.stroke(25);prior=state()
    text=find("undoNativeText");text.forceActiveFocus();text.setProperty("cursorPosition",6)
    QTest.keyClick(window,Qt.Key_X);QTest.keyClick(window,Qt.Key_C);QTest.qWait(60)
    assert text.property("text")=="nativexc"
    QTest.keyPress(window,Qt.Key_Z,ctrl);repeat(Qt.Key_Z,n=4);QTest.keyRelease(window,Qt.Key_Z,ctrl);QTest.qWait(80)
    assert text.property("text")=="native" and state()==prior,(text.property("text"),state(),prior)
    QTest.keyPress(window,Qt.Key_Z,mods);repeat(Qt.Key_Z,mods,n=4);QTest.keyRelease(window,Qt.Key_Z,mods);QTest.qWait(80)
    assert text.property("text")=="nativexc" and state()==prior
    print("SOUL_UNDO_REPEAT_NATIVE_PASS actual initial+auto-repeat key events, chronological art/selection undo and redo, empty no-op, remaps, nonrepeating tools, native text Undo/Redo")
