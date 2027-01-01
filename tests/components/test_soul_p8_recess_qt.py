"""Actual Soul Workspace translucent brush wells and exact independent cutouts."""
import os,tempfile,json
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QEvent,Qt,QCoreApplication,QPointF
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
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_p8_recess_harness.qml").resolve())))
    assert engine.rootObjects();window=engine.rootObjects()[0];QTest.qWait(250)
    def find(name):
        items=[window.contentItem()]
        while items:
            i=items.pop()
            if i.objectName()==name:return i
            items.extend(i.childItems())
        raise AssertionError(name)

    from PySide6.QtCore import QRect
    assert window.prepare();QTest.qWait(220)
    def rect(i):
        p=i.mapToScene(QPointF(0,0))
        return (p.x(),p.y(),i.width(),i.height())
    def px(i,x=2,y=2):
        p=i.mapToScene(QPointF(x,y)).toPoint()
        return window.grabWindow().pixelColor(p).getRgb()
    def measure(label):
        root=find("soulPane8BrushPreview")
        left=find("soulBrushPreviewDabBox");right=find("soulBrushPreviewStrokeBox")
        wheel=find("soulPane3WheelWell");list_bg=find("soulPane6ListBackground")
        ink=find("soulBrushPreviewDabInk");stroke=find("soulBrushPreviewStrokeInk")
        cuts=json.loads(window.cuts());assert len(cuts)==4,cuts
        for box in (left,right):
            expected=rect(box)
            assert any(all(abs(a-b)<.05 for a,b in zip(expected,(c["x"],c["y"],c["width"],c["height"]))) for c in cuts),(label,expected,cuts)
            assert abs(box.property("color").alphaF()-wheel.property("color").alphaF())<.004
            assert abs(box.property("color").alphaF()-list_bg.property("color").alphaF())<.004
        assert abs(rect(right)[0]-rect(left)[0]-left.width()-2)<.05
        assert ink.property("opacity")==stroke.property("opacity")==1
        assert find("soulBrushPreviewGuide").property("opacity")==.30
        lp=px(left);wp=px(wheel);rp=px(right);center=px(left,left.width()/2,left.height()/2)
        assert max(abs(a-b) for a,b in zip(lp,wp))<=3,(label,lp,wp)
        assert center[:3]==(255,0,0),(label,center)
        if os.environ.get("PA_P8_CAPTURE"):
            p=root.mapToScene(QPointF(0,0)).toPoint()
            window.grabWindow().copy(QRect(p.x(),p.y(),int(root.width()),int(root.height()))).save(os.path.join(os.environ["PA_P8_CAPTURE"],label+".png"))
        print("SOUL_P8_RECESS",label,"P3",wp,"P8 dab",lp,"P8 guide",rp,"full ink",center)
    measure("expanded-recess")
    assert window.compact();QTest.qWait(220);measure("compact-recess")
    assert window.blackInk();QTest.qWait(140)
    left=find("soulBrushPreviewDabBox");assert abs(left.property("color").alphaF()-.30)<.004
    assert px(left,left.width()/2,left.height()/2)[:3]==(0,0,0)
    assert window.hidePreview();QTest.qWait(180);assert len(json.loads(window.cuts()))==2
    assert window.showPreview();QTest.qWait(180);assert len(json.loads(window.cuts()))==4
    print("SOUL_P8_RECESS_NATIVE_PASS real shared backing, exact two box holes, opaque stroke and compact resize")
