"""Actual Ctrl+E and Ctrl+Shift+E merge keyboard paths and exact pixels."""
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
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_merge_hotkeys_harness.qml").resolve())))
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
    key(Qt.Key_I,Qt.NoModifier)
    expected=pick(34,25)
    assert expected.lower() not in ("#ff0000","#0000ff"),state()
    key(Qt.Key_P,Qt.NoModifier)
    assert window.lock(True)
    before=state()["layers"];key(Qt.Key_E);assert state()["layers"]==before and not view.property("mergeJob")
    status=find("soulArtworkOperationNotice");assert status.isVisible() and "UNLOCKED" in status.property("text")
    assert window.lock(False)
    # Actual row click then native shortcut, no synthetic forceActiveFocus.
    row=find("soulLayerEntry_layer-2")
    p=row.mapToScene(QPointF(row.width()/2,row.height()/2)).toPoint()
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(80)
    # The exact pointer row owns focus. A second key press during async
    # rendering cannot restart its receipt.
    QTest.keyClick(window,Qt.Key_E,ctrl)
    job=view.property("mergeJob");assert job
    seq=view.property("sampleSequence")
    QTest.keyClick(window,Qt.Key_E,ctrl)
    assert view.property("mergeJob") and view.property("sampleSequence")==seq
    wait_merge()
    assert status.isVisible() and "UNDO AVAILABLE" in status.property("text")
    assert len(state()["layers"])==1 and state()["selected"]=="layer-3",state()
    key(Qt.Key_I,Qt.NoModifier);assert pick(34,25)==expected
    key(Qt.Key_Z);assert len(state()["layers"])==2 and state()["selected"]=="layer-2"
    # Selected merge has exactly the same real bounded compositor.
    # Normal click establishes a single active layer; Shift adds it and the
    # clicked row to the exact existing merge set without changing the editing target.
    def click_row(id,mods=Qt.NoModifier):
        row=find("soulLayerEntry_"+id)
        point=row.mapToScene(QPointF(row.width()/2,row.height()/2)).toPoint()
        QTest.mouseClick(window,Qt.LeftButton,mods,point);QTest.qWait(90)
    click_row("layer-2")
    assert state()["mergeSelection"]==[] and state()["selected"]=="layer-2"
    click_row("layer-1",Qt.ShiftModifier)
    assert set(state()["mergeSelection"])=={"layer-1","layer-2"} and state()["selected"]=="layer-2",state()
    assert find("soulLayerMergeMark_layer-1").isVisible() and find("soulLayerMergeMark_layer-2").isVisible()
    click_row("layer-1",Qt.ShiftModifier)
    assert len(state()["mergeSelection"])==2
    click_row("layer-1",Qt.ControlModifier)
    assert state()["mergeSelection"]==["layer-2"] and state()["selected"]=="layer-2"
    click_row("layer-1")
    assert state()["mergeSelection"]==[] and state()["selected"]=="layer-1"
    click_row("layer-2")
    click_row("layer-1",Qt.ShiftModifier)
    assert set(state()["mergeSelection"])=={"layer-1","layer-2"} and state()["selected"]=="layer-2"
    key(Qt.Key_E,Qt.AltModifier|Qt.ShiftModifier);wait_merge()
    assert len(state()["layers"])==1 and state()["mergeSelection"]==[]
    key(Qt.Key_Z);assert len(state()["layers"])==2 and len(state()["mergeSelection"])==2
    key(Qt.Key_E);wait_merge();assert len(state()["layers"])==1
    assert window.addVisible()
    group_id=state()["selected"]
    before=state()["layers"];key(Qt.Key_E)
    assert state()["layers"]==before and "SAME FOLDER" in status.property("text") and status.isVisible()
    assert window.addHidden()
    hidden_id=state()["selected"];assert window.select(group_id)
    key(Qt.Key_E,ctrl|Qt.ShiftModifier);wait_merge()
    assert len(state()["layers"])==2 and any(r["id"]==hidden_id and not r["visible"] for r in state()["layers"]),state()
    key(Qt.Key_I,Qt.NoModifier);assert pick(34,25)==expected
    key(Qt.Key_I,Qt.NoModifier);assert pick(76,75).lower()=="#00ff00"
    key(Qt.Key_Z);assert len(state()["layers"])==3
    # Named Mode 3 is still an independent empty view, not a new owner.
    before_modes=state()["layers"]
    for n,name in [(3,"Magick"),(2,"History"),(1,"Layer")]:
        mode=find("soulPane6Mode_"+str(n));assert mode.property("labelText")==name
        point=mode.mapToScene(QPointF(mode.width()/2,mode.height()/2)).toPoint()
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,point);QTest.qWait(120)
        assert mode.property("selected") and state()["layers"]==before_modes
        if n==3:assert find("soulPane6ModeStatus").property("text")=="Magick" and find("soulPane6ModeStatus").isVisible()
        if n==2:assert find("soulPane6History").isVisible()
        if n==1:assert find("soulPane6ModeOne").isVisible()
    print("SOUL_MERGE_HOTKEY_NATIVE_PASS exact overlap, visible lock refusal and completion, actual row click Ctrl-E, Shift-click additive idempotent, Ctrl-click toggle, plain click reset, Shift-Alt-E selected and Ctrl-Shift-E group+hidden, undo")
