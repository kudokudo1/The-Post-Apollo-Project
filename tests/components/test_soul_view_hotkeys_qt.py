"""Real pointer and keyboard witness for scoped Soul View menu and exact logical grid."""
import os,tempfile,json
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QEvent,Qt,QCoreApplication,QPointF,QPoint
from PySide6.QtGui import QGuiApplication,QKeyEvent
from PySide6.QtQuick import QQuickWindow,QQuickItem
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
    def click(item):
        p=item.mapToScene(QPointF(item.width()/2,item.height()/2))
        QTest.mouseClick(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,QPoint(round(p.x()),round(p.y())))
        QTest.qWait(100)
    view=find("soulWorkspaceViewport")
    work=find("soulWorkspace")
    shift=Qt.KeyboardModifier.ShiftModifier;alt=Qt.KeyboardModifier.AltModifier
    before=state()
    click(find("soulRailTool_view"))
    expected={"rotate":"R","zoomIn":"Ctrl++","zoomOut":"Ctrl+-","zoom":"Ctrl+Alt+0","fitScreen":"Ctrl+0","reset":"Ctrl+@"}
    def face(row,name):
        pending=[row]
        while pending:
            i=pending.pop()
            if i.objectName()==name:return i
            pending.extend(i.childItems())
        raise AssertionError(name)
    for name,hint in expected.items():
        row=find("soulView_"+name)
        assert row.property("hotkeyHint")==hint and face(row,"soulMenuCommandHint").property("text")==hint and not row.property("labelText").endswith(hint),(name,row.property("labelText"))
    # Actual separate anchored label and hint faces, with one local HASH host.
    def assert_orange_hint(name,hint):
        row=find("soulView_"+name);label=face(row,"soulMenuCommandLabel");chord=face(row,"soulMenuCommandHint")
        assert chord.property("text")==hint and label.property("text")==row.property("labelText")
        assert row.property("primaryGlowHost")==label.parentItem() and row.property("labelGlowHost")==chord.parentItem()
        assert label.property("color").name()=="#55cfca" and chord.property("color").name()=="#ed981a"
        assert label.x()>=8 and chord.x()+chord.width()<=row.width()-8+.1
        img=window.grabWindow();orange=[];cyan=[]
        p=row.mapToScene(QPointF(0,0));x,y=int(p.x()),int(p.y())
        for yy in range(max(0,y+2),min(img.height(),y+int(row.height())-2)):
            for xx in range(max(0,x+2),min(img.width(),x+int(row.width())-2)):
                c=img.pixelColor(xx,yy)
                if c.red()>140 and c.green()>65 and c.red()>c.green()*1.18 and c.green()>c.blue()*1.65:orange.append(xx)
                if c.green()>110 and c.blue()>100 and c.red()<c.green()*.75:cyan.append(xx)
        assert orange and cyan and sum(orange)/len(orange)>sum(cyan)/len(cyan),(name,len(orange),len(cyan))
    QTest.mouseMove(window,QPoint(5,5));QTest.qWait(140)
    assert_orange_hint("zoomIn","Ctrl++")
    click(find("soulView_rotate"));assert view.property("viewRotation")==30
    click(find("soulView_zoomIn"));assert view.property("zoom")==1.25
    click(find("soulView_zoom"));assert view.property("zoom")==1 and view.property("viewRotation")==30
    click(find("soulView_reset"));assert view.property("viewRotation")==0
    find("soulView_zoomIn").forceActiveFocus()
    QTest.keyClick(window,Qt.Key_Plus,ctrl);QTest.qWait(70)
    assert view.property("zoom")==1.25
    QTest.keyClick(window,Qt.Key_Escape);QTest.qWait(70)
    assert not work.property("viewOpen")
    view.forceActiveFocus();QTest.qWait(80)
    def key(k,mods=none):
        QTest.keyClick(window,k,mods);QTest.qWait(75)
    key(Qt.Key_R);assert view.property("viewRotation")==30
    key(Qt.Key_Equal,ctrl);assert view.property("zoom")==1.5625
    key(Qt.Key_Plus,ctrl|shift);assert abs(view.property("zoom")-1.953125)<.0001
    key(Qt.Key_Minus,ctrl);assert abs(view.property("zoom")-1.5625)<.0001
    key(Qt.Key_0,ctrl|alt);assert view.property("zoom")==1 and view.property("viewRotation")==30
    key(Qt.Key_0,ctrl);assert view.property("zoom")!=1 and view.property("viewRotation")==30
    key(Qt.Key_At,ctrl);assert view.property("zoom")==1 and view.property("viewRotation")==0
    key(Qt.Key_R);key(Qt.Key_2,ctrl|shift);assert view.property("rotation")==0 and view.property("viewRotation")==0
    assert state()["marks"]==before["marks"] and state()["region"]==before["region"]
    assert window.rebindZoom()
    click(find("soulRailTool_view"));assert find("soulView_zoomIn").property("hotkeyHint")=="Ctrl+Q"
    QTest.mouseMove(window,QPoint(5,5));QTest.qWait(140)
    assert_orange_hint("zoomIn","Ctrl+Q")
    find("soulView_zoomIn").forceActiveFocus();key(Qt.Key_Equal,ctrl);assert view.property("zoom")==1
    key(Qt.Key_Q,ctrl);assert view.property("zoom")==1.25
    key(Qt.Key_Escape);view.forceActiveFocus();key(Qt.Key_Equal,ctrl);assert view.property("zoom")==1.25
    key(Qt.Key_Q,ctrl);assert view.property("zoom")==1.5625
    assert window.resetZoom()
    key(Qt.Key_V);assert state()["tool"]=="2:2"
    text=find("undoNativeText");text.forceActiveFocus();QTest.qWait(50)
    key(Qt.Key_0,ctrl);assert view.property("zoom")==1.5625
    print("SOUL_VIEW_HOTKEYS_NATIVE_PASS pointer actions, real keyboard aliases, zoom/rotation preservation, live rebind hints and native text focus")
