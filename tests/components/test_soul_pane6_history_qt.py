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
        pt=find("soulWorkspaceSquare").mapToScene(QPointF(x,y))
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

    def click(name):
        i=find(name);assert i.isVisible() and i.width()>0 and i.height()>0,(name,i.width(),i.height())
        pt=i.mapToScene(QPointF(i.width()/2,i.height()/2)).toPoint()
        assert 0<=pt.x()<window.width() and 0<=pt.y()<window.height(),(name,pt)
        QTest.mouseClick(window,left,none,pt);QTest.qWait(100)
    def hist():return window.property("history").toVariant()
    def state(index):click("soulPane6HistoryState_"+str(index));assert hist()["current"]==index,hist()
    def key(k,mods=Qt.KeyboardModifier.ControlModifier):
        view.forceActiveFocus();QTest.qWait(20);QTest.keyClick(window,k,mods);QTest.qWait(100)
    drag(20,20,40,40);first=window.property("maskSnapshot")
    drag(40,40,40,40,shift);second=window.property("maskSnapshot")
    assert window.fillSelection(25,25) and window.property("marks")==1
    filled=window.property("artwork")
    def artwork_pixel():
        todo=[find("soulWorkspaceSquare")]
        item=None
        while todo:
            i=todo.pop()
            if i.objectName()=="soulSceneArtworkComposite_"+window.property("boardId"):item=i;break
            todo.extend(i.childItems())
        assert item and item.isVisible()
        QTest.qWait(500)
        result=item.grabToImage()
        QTest.qWait(150);image=result.image();assert not image.isNull()
        return sum(1 for y in range(image.height()) for x in range(image.width()) if image.pixelColor(x,y).name()=="#ff00ff" and image.pixelColor(x,y).alpha()>250)
    assert artwork_pixel()>0
    assert find("soulPane6Mode_2").property("labelText")=="Memory"
    click("soulPane6Mode_2")
    pane=find("soulPane6History");assert pane.isVisible() and find("soulPane6MemoryHeading").property("text")=="MEMORY"
    assert find("soulPane6Mode_2").property("selected")
    assert hist()["current"]==3 and len(hist()["rows"])==4,hist()
    assert hist()["rows"][1]["label"].startswith("Selection") and hist()["rows"][3]["label"]=="Fill selection"
    state(1);assert window.property("maskSnapshot")==first and window.property("marks")==0 and artwork_pixel()==0
    state(3);assert window.property("maskSnapshot")==second and window.property("artwork")==filled and artwork_pixel()>0
    key(Qt.Key_Z);assert hist()["current"]==2 and window.property("marks")==0
    key(Qt.Key_Z,Qt.KeyboardModifier.ControlModifier|Qt.KeyboardModifier.ShiftModifier)
    assert hist()["current"]==3 and window.property("artwork")==filled
    # New edit after rewind follows existing future discard semantics.
    state(1);drag(100,100,10,10,shift);assert hist()["current"]==2 and len(hist()["rows"])==3
    assert all(not row["future"] for row in hist()["rows"])
    # Other canvas does not inherit journal. Returning restores its exact history.
    original=window.property("boardId");old=hist()
    assert window.spawnBoard();QTest.qWait(150)
    assert hist()["boardId"]!=original and len(hist()["rows"])==1
    assert window.chooseBoard(original);QTest.qWait(150)
    assert hist()==old
    # A later selection on another actual layer is still board chronology.
    assert window.addVector();QTest.qWait(100)
    drag(100,100,10,10)
    assert hist()["current"]==4 and window.property("layerId")=="layer-2"
    assert window.chooseLayer("layer-1")
    key(Qt.Key_Z);assert hist()["current"]==3 and window.property("layerId")=="layer-2" and not window.property("hasRegion")
    key(Qt.Key_Z,Qt.KeyboardModifier.ControlModifier|Qt.KeyboardModifier.ShiftModifier)
    assert hist()["current"]==4 and window.property("pixels")==100
    # Jump across actual layer creation and selection; later state restores both.
    state(2);assert window.property("layerCount")==1
    state(4);assert window.property("layerCount")==2 and window.property("pixels")==100
    assert window.chooseLayer("layer-1") and window.markMask() and window.leaveMask()
    assert hist()["current"]==5 and window.property("hasMask")
    state(4);assert not window.property("hasMask")
    state(5);assert window.property("hasMask")
    # An unjournaled lock prevents crossing the earlier affected operation:
    # exact whole jump refusal restores document and all retained entries.
    assert window.chooseLayer("layer-2");drag(120,120,10,10,shift)
    assert window.chooseLayer("layer-1") and window.layerLock(True)
    saved=window.property("artwork");timeline=hist()
    click("soulPane6HistoryState_0")
    assert hist()==timeline and window.property("artwork")==saved and "REFUSED" in window.property("documentNotice")
    print("PASS: actual P6 History pointer jumps, exact native fill pixels, board/layer/selection/mask chronology, keyboard, branch discard, atomic refusal")
