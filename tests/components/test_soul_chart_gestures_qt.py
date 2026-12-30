"""Actual Shift straight brush and Ctrl+Alt brush size mouse gestures."""
import os,tempfile,json
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QEvent,Qt,QCoreApplication,QPoint,QPointF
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
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_chart_gestures_harness.qml").resolve())))
    assert engine.rootObjects();window=engine.rootObjects()[0];QTest.qWait(250)
    def find(name):
        items=[window.contentItem()]
        while items:
            i=items.pop()
            if i.objectName()==name:return i
            items.extend(i.childItems())
        raise AssertionError(name)




    def state():return json.loads(window.state())
    def records():return json.loads(window.records())
    def pt(x,y):return window.point(x,y).toPoint()
    def key(k,mods=Qt.NoModifier):QTest.keyClick(window,k,mods);QTest.qWait(50)
    view=find("soulWorkspaceViewport");assert view.hasActiveFocus()
    key(Qt.Key_B);assert state()["tool"]=="1:2"
    start,mid,end=pt(25,25),pt(42,48),pt(62,29)
    QTest.mousePress(window,Qt.LeftButton,Qt.ShiftModifier,start);QTest.qWait(50)
    QTest.mouseMove(window,mid,50);QTest.qWait(50)
    a=json.loads(window.pending());assert a["tool"]=="brush" and len(a["points"])==2
    QTest.mouseMove(window,end,50);QTest.qWait(50)
    b=json.loads(window.pending());assert len(b["points"])==2 and b["points"][0]==a["points"][0] and b["points"][1]!=a["points"][1]
    QTest.mouseRelease(window,Qt.LeftButton,Qt.ShiftModifier,end);QTest.qWait(150)
    r=records();assert len(r)==1 and r[0]["tool"]=="brush" and r[0]["points"]==b["points"]
    assert "straight" not in r[0] # no durable schema change
    width=state()["thickness"]
    mods=Qt.ControlModifier|Qt.AltModifier
    QTest.mousePress(window,Qt.LeftButton,mods,start);QTest.qWait(50)
    QTest.mouseMove(window,mid,50);QTest.qWait(50)
    assert state()["thickness"]>width and json.loads(window.pending()) is None and records()==r
    QTest.mouseRelease(window,Qt.LeftButton,mods,mid);QTest.qWait(100)
    assert state()["thickness"]>width and records()==r
    # Ordinary unmodified gesture preserves the existing polyline behavior.
    QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,start);QTest.mouseMove(window,mid,50);QTest.mouseMove(window,end,50);QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,end);QTest.qWait(100)
    assert len(records())==2 and len(records()[1]["points"])>=3
    # Physical middle mouse is scoped to the selected board and shares
    # chronological Undo. A drag (even returning to start) only pans.
    def middle(point):
        QTest.mouseClick(window,Qt.MiddleButton,Qt.NoModifier,point);QTest.qWait(140)
    middle(pt(35,35));assert records()==r
    key(Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier);assert len(records())==2
    initial=records()
    start=pt(40,40);moved=start+QPoint(38,25)
    camera=(view.property("contentX"),view.property("contentY"))
    QTest.mousePress(window,Qt.MiddleButton,Qt.NoModifier,start);QTest.mouseMove(window,moved,70);QTest.qWait(70)
    assert (view.property("contentX"),view.property("contentY"))!=camera and records()==initial
    QTest.mouseMove(window,start,70);QTest.mouseRelease(window,Qt.MiddleButton,Qt.NoModifier,start);QTest.qWait(100)
    assert records()==initial
    key(Qt.Key_R);assert view.property("viewRotation")==30
    middle(pt(35,35));assert records()==r
    # Native editor focus keeps ownership even if user middle-clicks canvas.
    text=find("eyedropperText");text.forceActiveFocus();assert text.hasActiveFocus()
    middle(pt(35,35));assert records()==r
    view.forceActiveFocus()
    # A held paint gesture cannot be interrupted by a middle-button Undo.
    start=pt(35,35);end=pt(48,48)
    QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,start);QTest.qWait(50)
    assert json.loads(window.pending()) is not None
    middle(start);assert records()==r and json.loads(window.pending()) is not None
    QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,end);QTest.qWait(100)
    assert len(records())==2
    middle(pt(35,35));assert records()==r
    # A real selection receipt is chronological, like Ctrl+Z.
    assert window.makeRegion() and json.loads(window.selection())
    middle(pt(35,35));assert json.loads(window.selection()) is None and records()==r
    # The middle-button rail-divider receiver still owns its local lock.
    divider=find("soulRailBoundary_left-inner")
    locked=divider.property("locked")
    middle(divider.mapToScene(QPointF(divider.width()/2,divider.height()/2)).toPoint())
    assert divider.property("locked")!=locked and records()==r
    middle(divider.mapToScene(QPointF(divider.width()/2,divider.height()/2)).toPoint())
    assert divider.property("locked")==locked and records()==r
    # Right-held eye has its own exclusive sampling receipt.
    QTest.mousePress(window,Qt.RightButton,Qt.NoModifier,pt(35,35));QTest.qWait(80)
    assert view.property("rightEyeHeld")
    middle(pt(35,35));assert records()==r
    QTest.mouseRelease(window,Qt.RightButton,Qt.NoModifier,pt(35,35));QTest.qWait(350)
    middle(pt(35,35));assert records()==[]
    middle(pt(35,35));assert records()==[]
    print("SOUL_CHART_GESTURES_NATIVE_PASS actual bent pointer path produces two endpoint Brush stroke, size drag no artwork, ordinary stroke unchanged, middle Undo, drag pan, rotated and focused-editor guards")
