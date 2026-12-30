"""Actual P6 availability transitions, physical fade and guarded clicks."""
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
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_layer_availability_harness.qml").resolve())))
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
    assert view.hasActiveFocus() and window.layoutRail();QTest.qWait(200)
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

    def click_slot(n):
        item=find("soulPane6SecondRight_"+str(n))
        rail=find("soulPane6LowerViewport")
        rail.setProperty("contentY",max(0,rail.property("contentHeight")-rail.height()))
        QTest.qWait(120)
        assert item.isVisible(),(n,item.width(),item.height(),rail.height(),rail.property("contentHeight"))
        p=item.mapToScene(QPointF(item.width()/2,item.height()/2)).toPoint()
        assert 0<=p.x()<window.width() and 0<=p.y()<window.height(),p
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(60)

    import math
    def slot(n):return find("soulPane6SecondRight_"+str(n))
    def upper(n):return find("soulPane6LowerButton_"+str(n))
    def available(i,value):
        assert i.property("available")==value and abs(i.opacity()-(1 if value else .34))<.01,(i.objectName(),i.property("available"),i.opacity())
    assert not slot(4).property("available") and not slot(5).property("available")
    assert not upper(1).property("available")
    assert slot(1).property("available") and slot(2).property("available") and slot(6).property("available") and slot(8).property("available")
    assert slot(7).property("interactive") and slot(7).opacity()==1
    assert window.prep();QTest.qWait(250)
    for item in [slot(4),slot(5),upper(1),slot(6),slot(7),slot(8)]:available(item,True)
    rail=find("soulPane6LowerViewport");rail.setProperty("contentY",max(0,rail.property("contentHeight")-rail.height()));QTest.qWait(100)
    QTest.mouseMove(window,QPointF(3,3).toPoint());QTest.qWait(150)
    button=slot(4);origin=button.mapToScene(QPointF(0,0))
    def bright():
        image=window.grabWindow();x=int(origin.x());y=int(origin.y())
        return sum(max(image.pixelColor(xx,yy).red(),image.pixelColor(xx,yy).green(),image.pixelColor(xx,yy).blue())>120 for xx in range(x,x+int(button.width())) for yy in range(y,y+int(button.height())))
    active_bright=bright()
    assert window.lock(True);QTest.qWait(250)
    for item in [slot(4),slot(5),upper(1),slot(6),slot(7),slot(8)]:available(item,False)
    assert bright()<active_bright,(bright(),active_bright)
    assert upper(4).property("available")
    for name in ["soulPane6Choice_1","soulPane6Choice_2"]:
        combo=find(name);assert not combo.isEnabled() and abs(combo.opacity()-.34)<.01
    before=state()["layers"];click_slot(4);wait_merge();assert state()["layers"]==before
    assert window.lock(False);QTest.qWait(150);available(slot(4),True)
    # Real clipping button makes otherwise valid partial merge/transfer unavailable.
    rail.setProperty("contentY",0);QTest.qWait(100)
    clip=upper(1);p=clip.mapToScene(QPointF(clip.width()/2,clip.height()/2)).toPoint()
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(120)
    assert state()["layers"][1].get("clipBaseId")=="layer-1"
    available(slot(4),False);available(slot(5),False);available(clip,True)
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(120)
    assert not state()["layers"][1].get("clipBaseId");available(slot(5),True)
    view.forceActiveFocus();key(Qt.Key_G,Qt.ControlModifier|Qt.AltModifier)
    assert state()["layers"][1].get("clipBaseId")=="layer-1";available(slot(5),False)
    key(Qt.Key_G,Qt.ControlModifier|Qt.AltModifier)
    assert not state()["layers"][1].get("clipBaseId");available(slot(5),True)
    click_slot(6);QTest.qWait(100)
    available(slot(4),False);available(slot(5),False);available(slot(6),True);available(slot(7),False)
    click_slot(6);QTest.qWait(100);available(slot(5),True);available(slot(7),True)
    assert window.folder();assert window.lockParent();QTest.qWait(150)
    for item in [slot(1),slot(2),slot(3),slot(4),slot(5),slot(6),slot(8),upper(1),upper(4)]:available(item,False)
    assert find("soulLayerVisibility_layer-2").isEnabled() and find("soulLayerActive_layer-2").isEnabled()
    print("SOUL_LAYER_AVAILABILITY_NATIVE_PASS actual faded pixels, lock/clip/mask/folder state, disabled pointer no mutation, locked rows still selectable")
