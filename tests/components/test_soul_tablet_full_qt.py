"""Full native Soul workspace with actual QTabletEvent delivery and resulting ink."""
import os,tempfile,json
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QEvent,Qt,QCoreApplication,QPointF,QPoint
from PySide6.QtGui import QGuiApplication,QMouseEvent,QTabletEvent,QPointingDevice,QInputDevice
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
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_tablet_full_harness.qml").resolve())))
    assert engine.rootObjects();window=engine.rootObjects()[0];QTest.qWait(250)
    def find(name):
        items=[window.contentItem()]
        while items:
            i=items.pop()
            if i.objectName()==name:return i
            items.extend(i.childItems())
        raise AssertionError(name)
    def state():return json.loads(window.state())
    view=find("soulWorkspaceViewport");view.forceActiveFocus();QTest.qWait(80)
    dev=QPointingDevice("Synthetic tablet witness",7312,QInputDevice.DeviceType.Stylus,
        QPointingDevice.PointerType.Pen,QInputDevice.Capability.Position|QInputDevice.Capability.Pressure,1,3)
    L=Qt.MouseButton.LeftButton;N=Qt.MouseButton.NoButton;none=Qt.KeyboardModifier.NoModifier;tick=100
    def scene(x,y):
        b=state();return view.mapToScene(QPointF(view.screenAt(b["x"]+x,b["y"]+y)))
    def send(t,x,y,pressure=.5,tablet=True,companion=False):
        global tick
        p=scene(x,y);g=QPointF(window.mapToGlobal(p.toPoint()))+(p-QPointF(p.toPoint()))
        button=L if t!=1 else N;buttons=N if t==2 else L
        if tablet:
            e=QTabletEvent([QEvent.TabletPress,QEvent.TabletMove,QEvent.TabletRelease][t],dev,p,g,pressure,0,0,0,0,0,none,button,buttons)
            tick+=1;e.setTimestamp(tick);QCoreApplication.sendEvent(window,e)
        if companion or not tablet:
            e=QMouseEvent([QEvent.MouseButtonPress,QEvent.MouseMove,QEvent.MouseButtonRelease][t],p,p,g,button,buttons,none,Qt.MouseEventSynthesizedByQt)
            tick+=1;e.setTimestamp(tick);QCoreApplication.sendEvent(window,e)
        QTest.qWait(20)
    def gesture(label,y,tablet=True,companion=False,expect=True):
        before=state();pan=(view.property("contentX"),view.property("contentY"))
        send(0,15,y,.35,tablet,companion)
        mid=state()
        print(label,"pressed:",bool(mid["pending"]),view.property("tabletInkContact"),mid["notice"],mid["penObservation"],flush=True)
        for x,pressure in [(24,.5),(42,.7),(65,.9),(90,1)]:
            send(1,x,y,pressure,tablet,companion)
        send(2,90,y,0,tablet,companion);QTest.qWait(150)
        after=state();print(label,"marks:",len(before["marks"]),len(after["marks"]),"notice:",after["notice"],flush=True)
        assert not view.property("tabletInkContact") and not after["pending"],label
        if expect:
            assert len(after["marks"])==len(before["marks"])+1,(label,after)
            assert (view.property("contentX"),view.property("contentY"))==pan,(label,"panned")
            mark=after["marks"][-1];assert mark["points"][0]==[15,y] or abs(mark["points"][0][0]-15)<.1,(label,mark)
            if tablet and before["pressure"]:assert mark["pressure"][0][0]==350 and mark["pressure"][-1][0]==1000,(label,mark)
            p=scene(65,y);frame=window.grabWindow();c=frame.pixelColor(round(p.x()),round(p.y()))
            assert c.red()>110 and c.red()>c.green()*1.4,(label,c.name())
        return after
    assert window.setup(False,"1:2");view.zoomCenter(2);view.centerSelected();QTest.qWait(100)
    gesture("ordinary brush pressure off native-only",20)
    assert window.setup(True,"1:2")
    gesture("ordinary brush pressure on native+companion",45,companion=True)
    view.cameraCommand("flipVertical");view.cameraCommand("rotateRight")
    gesture("rotated mirrored brush",75,companion=True)
    view.cameraCommand("reset")
    assert window.createAnimated();QTest.qWait(200);view.centerSelected();assert window.selectCel(1);QTest.qWait(150)
    gesture("animated cel brush native",25,companion=True)
    after=gesture("synthetic-only fallback",65,tablet=False)
    assert "pressure" not in after["marks"][-1] and after["inputKind"]=="compatibility"
    # Some platforms deliver a companion press before the real tablet
    # press. The tentative fallback must be retired, not committed.
    before=state();send(0,15,95,.4,False);assert state()["pending"]
    send(0,15,95,.4,True);assert state()["pending"]["mark"]["pressure"][0][0]==400
    send(1,60,95,.8,True,True);send(2,60,95,0,True,True);QTest.qWait(150)
    after=state();assert len(after["marks"])==len(before["marks"])+1 and after["marks"][-1]["pressure"][0][0]==400
    assert not after["pending"] and after["inputKind"]=="tablet" and after["penObservation"]["name"]=="Synthetic tablet witness"
    # Test overlay shares the real mirrored camera and never writes artwork.
    view.cameraCommand("flipHorizontal");view.cameraCommand("rotateRight")
    window.openTest();QTest.qWait(150)
    overlay=find("soulPenTestOverlay");assert overlay.isVisible()
    before=state()
    def testPoint(sx,sy):
        local=view.mapFromScene(QPointF(sx,sy));doc=view.logicalAt(local.x(),local.y());b=state()
        return doc.x()-b["x"],doc.y()-b["y"]
    def testGesture(y,tablet):
        start=testPoint(680,y);end=testPoint(780,y)
        send(0,*start,.35,tablet);send(1,*end,.8,tablet);send(2,*end,0,tablet)
        QTest.qWait(150)
        sample=overlay.property("testMark").toVariant()
        p=scene(*end);c=window.grabWindow().pixelColor(round(p.x()),round(p.y()))
        assert c.green()>110 and c.blue()>110 and c.red()<c.green(),(c.name(),sample)
        return sample
    mark=testGesture(390,True)
    assert mark["pressure"][0][0]==350 and mark["pressure"][-1][0]==800,mark
    mark=testGesture(480,False)
    assert "pressure" not in mark and state()["inputKind"]=="compatibility",mark
    assert state()["marks"]==before["marks"] and not state()["pending"]
    window.closeTest()
    print("FULL_TABLET_WITNESS_DONE",flush=True)
