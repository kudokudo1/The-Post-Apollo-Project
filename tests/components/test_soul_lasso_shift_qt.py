"""Actual Soul Workspace, pointer region union and focused deselection."""
import os,tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPointF,QEvent,Qt,QCoreApplication
from PySide6.QtGui import QGuiApplication,QMouseEvent
from PySide6.QtQuick import QQuickWindow
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest
app=QGuiApplication([]);engine=QQmlApplicationEngine()
with tempfile.TemporaryDirectory() as d:
    # Bare-Qt test does not mount a real Quickshell native process helper.
    # The actual non-astronomical artwork view is used; fail if the unused
    # sky process is somehow started.
    q=Path(d)/"Quickshell";q.mkdir();(q/"qmldir").write_text("module Quickshell\nsingleton Quickshell 1.0 Quickshell.qml\n")
    (q/"Quickshell.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject {function shellPath(p){return p;}}\n")
    io=q/"Io";io.mkdir();(io/"qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nStdioCollector 1.0 StdioCollector.qml\n")
    (io/"Process.qml").write_text('''import QtQuick
QtObject{
 property bool running:false;property bool stdinEnabled:false;property var command;property var stdout
 signal started();signal exited(int code)
 onRunningChanged:if(running)throw new Error("Unexpected sky subprocess")
 function write(v){throw new Error("Unexpected sky write")}
}''')
    (io/"StdioCollector.qml").write_text("import QtQuick\nQtObject {property string text: \"\"}\n")
    engine.addImportPath(d)
    engine.addImportPath(str(Path(__file__).resolve().parents[1]/"fixtures"/"qt-imports"))
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_lasso_shift_harness.qml").resolve())))
    assert engine.rootObjects()
    window=engine.rootObjects()[0];QTest.qWait(400)
    def find(name):
        queue=[window.contentItem()]
        while queue:
            i=queue.pop()
            if i.objectName()==name:return i
            queue.extend(i.childItems())
        raise AssertionError(name)
    view=find("soulWorkspaceViewport");board=find("soulWorkspaceSquare")
    view.forceActiveFocus();QTest.qWait(100)
    artwork=window.property("artwork")
    shift=Qt.KeyboardModifier.ShiftModifier
    none=Qt.KeyboardModifier.NoModifier
    left=Qt.MouseButton.LeftButton
    def event(kind,x,y,mods,button,buttons):
        pt=board.mapToScene(QPointF(x,y))
        screen=window.mapToGlobal(pt.toPoint())
        ev=QMouseEvent(kind,pt,pt,QPointF(screen),button,buttons,mods)
        QCoreApplication.sendEvent(window,ev)
        QTest.qWait(10)
    def drag(x,y,w,h,modifier=none,mid=None):
        event(QEvent.Type.MouseButtonPress,x,y,modifier,left,left)
        event(QEvent.Type.MouseMove,x+w,y,modifier,Qt.MouseButton.NoButton,left)
        assert window.property("selecting"),(x,y,window.property("pixels"))
        expected="add" if modifier==shift else window.property("selectionOperation")
        assert window.property("gestureOperation")==expected
        if mid:mid()
        for px,py in ((x+w,y+h),(x,y+h),(x,y)):
            event(QEvent.Type.MouseMove,px,py,none,Qt.MouseButton.NoButton,left)
        event(QEvent.Type.MouseButtonRelease,x,y,none,left,Qt.MouseButton.NoButton)
        QTest.qWait(100)
        assert not window.property("selecting")
    drag(20,20,40,40)
    assert window.property("pixels")==1600
    drag(40,40,40,40,shift)
    assert window.property("pixels")==2800 and window.contains(25,25) and window.contains(75,75)
    drag(100,100,20,20,shift)
    assert window.property("pixels")==3200 and window.contains(110,110)
    assert window.property("selectionOperation")=="replace"
    drag(120,20,30,30)
    assert window.property("pixels")==900 and not window.contains(25,25)
    # Baseline Subtract survives the temporary Shift add.
    window.baseline("subtract")
    drag(20,20,20,20,shift)
    assert window.property("pixels")==1300 and window.property("selectionOperation")=="subtract"
    drag(20,20,10,10)
    assert window.property("pixels")==1200
    # Native text Ctrl+D never reaches document owner.
    text=find("lassoNativeText");text.forceActiveFocus();QTest.qWait(50)
    QTest.keyClick(window,Qt.Key.Key_D,Qt.KeyboardModifier.ControlModifier);QTest.qWait(50)
    assert window.property("pixels")==1200
    view.forceActiveFocus();QTest.qWait(50)
    QTest.keyClick(window,Qt.Key.Key_D,Qt.KeyboardModifier.ControlModifier);QTest.qWait(50)
    assert not window.property("hasRegion")
    drag(20,20,20,20,shift)
    assert window.property("pixels")==400 # Shift from empty selection
    # Ctrl+D cancels an actively traced lasso instead of applying on release.
    def cancel():
        view.forceActiveFocus()
        QTest.keyClick(window,Qt.Key.Key_D,Qt.KeyboardModifier.ControlModifier);QTest.qWait(50)
        assert not window.property("selecting") and not window.property("hasRegion")
    drag(60,60,20,20,shift,mid=cancel)
    assert not window.property("hasRegion") and window.property("artwork")==artwork
    def chord(key,mods=Qt.KeyboardModifier.ControlModifier):
        view.forceActiveFocus();QTest.qWait(20);QTest.keyClick(window,key,mods);QTest.qWait(80)
    def undo():chord(Qt.Key.Key_Z)
    def redo():chord(Qt.Key.Key_Z,Qt.KeyboardModifier.ControlModifier|Qt.KeyboardModifier.ShiftModifier)
    window.baseline("replace");drag(20,20,40,40);a=window.property("maskSnapshot")
    drag(40,40,40,40,shift);b=window.property("maskSnapshot")
    assert a!=b and window.property("pixels")==2800
    undo();assert window.property("maskSnapshot")==a
    redo();assert window.property("maskSnapshot")==b
    chord(Qt.Key.Key_D);assert not window.property("hasRegion")
    undo();assert window.property("maskSnapshot")==b
    chord(Qt.Key.Key_Z,Qt.KeyboardModifier.AltModifier);assert not window.property("hasRegion")
    undo();assert window.property("maskSnapshot")==b and window.property("artwork")==artwork
    # The actual fill is newer than selection, so undo removes fill first,
    # then the previous selection edit. Redo reconstructs in original order.
    assert window.fillSelection(25,25) and window.property("marks")==1
    filled=window.property("artwork")
    undo();assert window.property("marks")==0 and window.property("maskSnapshot")==b
    undo();assert window.property("maskSnapshot")==a
    redo();assert window.property("maskSnapshot")==b and window.property("marks")==0
    redo();assert window.property("artwork")==filled and window.property("marks")==1
    # Per-layer masks are separate; selecting another layer never copies its
    # mask or history to the current owner.
    assert window.addLayer();assert not window.property("hasRegion")
    drag(100,100,10,10);other=window.property("maskSnapshot")
    assert window.chooseLayer("layer-1");assert window.property("maskSnapshot")==b
    assert window.chooseLayer("layer-2");assert window.property("maskSnapshot")==other
    undo();assert not window.property("hasRegion")
    redo();assert window.property("maskSnapshot")==other
    assert window.chooseLayer("layer-1") and window.property("maskSnapshot")==b and window.property("marks")==1
    window.baseline("intersect");drag(20,20,20,20);intersection=window.property("maskSnapshot")
    assert window.property("pixels")==400
    undo();assert window.property("maskSnapshot")==b
    redo();assert window.property("maskSnapshot")==intersection
    window.baseline("replace");assert window.syntheticWand() and window.property("pixels")==240*240
    undo();assert window.property("maskSnapshot")==intersection
    redo();assert window.property("pixels")==240*240
print("PASS: native Shift Lasso union, Ctrl+D focus/cancel, exact selection undo/redo, reversible clear, chronological fill, isolated layer mask history")
