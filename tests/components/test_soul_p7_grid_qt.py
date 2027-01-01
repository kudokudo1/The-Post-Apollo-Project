"""Actual Soul P7 native compact/expanded aligned preset and placement grip."""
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
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_p7_grid_harness.qml").resolve())))
    assert engine.rootObjects();window=engine.rootObjects()[0];QTest.qWait(250)
    def find(name):
        items=[window.contentItem()]
        while items:
            i=items.pop()
            if i.objectName()==name:return i
            items.extend(i.childItems())
        raise AssertionError(name)

    from PySide6.QtCore import QRect
    def state():return json.loads(window.state())
    def local(item,pane):return item.mapToItem(pane,QPointF(0,0))
    def center(item):return item.mapToScene(QPointF(item.width()/2,item.height()/2)).toPoint()
    def button(n):return find("soulBrushSizePreset_"+str(n).replace(".","_"))
    sizes=[1,1.5,2,2.5,3,4,5,7,10,12,15,20,25,30,40,50,60,70,80,90,100,150,200,300,400,500,600,700,1000]
    def qualify(w,label):
        assert window.setRail(w);QTest.qWait(220)
        pane=find("soulPane7BrushSizes");view=find("soulPane7BrushViewport")
        grip=find("soulPane7Heading");gripHit=find("soulPanePlacementGrip_7")
        bar=find("soulPane7BrushScrollbar")
        plan=pane.property("gridPlan").toVariant();columns=int(plan["columns"])
        assert columns>=1 and 8<=grip.width()<=12 and abs(gripHit.width()-grip.width())<.01
        assert local(grip,pane).x()==0 and local(grip,pane).y()==0
        assert bar.isVisible() and view.property("contentHeight")>view.height()
        assert abs(local(bar,pane).y())<.03 and abs(bar.height()-pane.height())<.03,(label,bar.y(),bar.height(),pane.height())
        assert abs(local(bar,pane).x()+bar.width()+1-pane.width())<.03,(local(bar,pane).x(),bar.width(),pane.width())
        for i in range(columns):
            a=button(sizes[i]);b=button(sizes[i+columns])
            pa,pb=local(a,pane),local(b,pane)
            assert abs(pa.x()-pb.x())<.03 and abs(a.width()-b.width())<.03,(label,i,pa,pb,a.width(),b.width())
            assert a.width()>=22 and abs(pb.y()-pa.y()-22)<.1
            assert pa.x()+a.width()<=local(bar,pane).x()+.1
        assert view.x()==grip.width()+2
        # The full-height rail must be physically usable above the scroll
        # viewport, not just a painted extension. Both end clicks map the
        # exact content ends, without touching the pinned size or drag star.
        fixed=local(button(sizes[0]),pane)
        before=state()["thickness"]
        def railClick(y):
            point=bar.mapToScene(QPointF(bar.width()/2,y)).toPoint()
            QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,point);QTest.qWait(80)
        railClick(bar.height()-2)
        assert abs(view.property("contentY")-(view.property("contentHeight")-view.height()))<.5,label
        railClick(1)
        assert abs(view.property("contentY"))<.5 and local(button(sizes[0]),pane)==fixed,label
        assert state()["thickness"]==before
        thumbStart=bar.mapToScene(QPointF(bar.width()/2,bar.property("starHandleSize")/2)).toPoint()
        thumbEnd=bar.mapToScene(QPointF(bar.width()/2,bar.height()-2)).toPoint()
        QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,thumbStart)
        QTest.mouseMove(window,thumbEnd,80)
        QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,thumbEnd);QTest.qWait(100)
        assert abs(view.property("contentY")-(view.property("contentHeight")-view.height()))<.5,label
        railClick(1)
        assert abs(view.property("contentY"))<.5 and state()["thickness"]==before
        p=pane.mapToScene(QPointF(0,0)).toPoint()
        if os.environ.get("PA_P7_CAPTURE"):
            window.grabWindow().copy(QRect(p.x(),p.y(),int(pane.width()),int(pane.height()))).save(os.path.join(os.environ["PA_P7_CAPTURE"],label+".png"))
        print("SOUL_P7_GRID",label,"pane",pane.width(),pane.height(),"columns",columns,"cell",plan["cell"],"grip",grip.width(),"scroll",bar.width())
        return pane,view,columns
    assert window.prepare()
    pane,view,n=qualify(48,"compact")
    assert n==1
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,center(button(1)));QTest.qWait(60);assert state()["thickness"]==1
    last=button(1000);view.reveal(last);QTest.qWait(100);assert local(last,view).y()>=0 and local(last,view).y()+last.height()<=view.height()+.2
    view.reveal(button(1));QTest.qWait(80)
    pane,view,n=qualify(180,"expanded")
    assert n>=3
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,center(button(1.5)));QTest.qWait(60);assert state()["thickness"]==1.5
    # The unchanged actual placement owner must recognize the exact star hit
    # surface and allow P7 to join another pane; it cannot consume preset clicks.
    grip=find("soulPanePlacementGrip_7");target=find("soulNumberedPane_3")
    p,q=center(grip),center(target)
    QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,p)
    QTest.mouseMove(window,p+QPointF(8,0).toPoint(),30);QTest.mouseMove(window,q,60);QTest.qWait(150)
    assert state()["placingKind"]=="pane" and state()["preview"]["stackTarget"]==3,state()
    QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,q);QTest.qWait(250)
    assert state()["group"]["members"]==[3,7],state()
    print("SOUL_P7_GRID_NATIVE_PASS aligned rows, scroll, fractional preset, actual star pointer placement")
