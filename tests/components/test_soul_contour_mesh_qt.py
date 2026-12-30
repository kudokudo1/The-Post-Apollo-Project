"""Real pointer and keyboard witness for scoped Soul View menu and exact logical grid."""
import os,tempfile,json,subprocess,sys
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
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_contour_mesh_harness.qml").resolve())))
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
    assert window.prepare()
    view.zoomCenter(4);view.centerSelected();view.forceActiveFocus();QTest.qWait(120)
    before=state()
    QTest.keyClick(window,Qt.Key_J);QTest.qWait(120)
    for _ in range(50):
        if state()["mesh"]:break
        QTest.qWait(100)
    source=state();assert source["mesh"] and source["mesh"]["kind"]=="contour",source["notice"]
    assert source["marks"]==before["marks"] and source["region"]==before["region"]
    node=source["nodes"].index([40,36])
    handle=find("soulMeshNode_"+str(node));p=handle.mapToScene(QPointF(handle.width()/2,handle.height()/2))
    a=QPoint(round(p.x()),round(p.y()));b=QPoint(a.x()+32,a.y()-16)
    QTest.mousePress(window,Qt.MouseButton.LeftButton,none,a);QTest.mouseMove(window,b,100);QTest.mouseRelease(window,Qt.MouseButton.LeftButton,none,b);QTest.qWait(200)
    edited=state();assert abs(edited["nodes"][node][0]-48)<.25 and abs(edited["nodes"][node][1]-32)<.25,(edited["nodes"][node],edited["notice"])
    assert len(edited["preview"])==2 and edited["marks"]==before["marks"]
    assert edited["region"]==before["region"]
    # Actual committed raster patch: concave tip changed, separate ring/hole exact.
    patch=edited["preview"][1]
    def sample(x,y):
        xx=x-patch["x"];yy=y-patch["y"]
        for u,v,w,r,g,b,a in patch["runs"]:
            if v==yy and u<=xx<u+w:return [r,g,b,a]
        return [0,0,0,0]
    assert sample(42,36)==[255,0,0,255] and sample(30,20)==[0,0,0,0]
    assert sample(70,32)==[0,0,0,0] and sample(57,30)==[0,255,0,255]
    image=window.grabWindow();assert not image.isNull()
    assert window.reset() and state()["nodes"]==source["nodes"] and not state()["preview"]
    # Reset and repeat actual drag, then apply and undo/redo same source.
    handle=find("soulMeshNode_"+str(node));p=handle.mapToScene(QPointF(handle.width()/2,handle.height()/2));a=QPoint(round(p.x()),round(p.y()));b=QPoint(a.x()+32,a.y()-16)
    QTest.mousePress(window,Qt.MouseButton.LeftButton,none,a);QTest.mouseMove(window,b,100);QTest.mouseRelease(window,Qt.MouseButton.LeftButton,none,b);QTest.qWait(120)
    assert window.apply();committed=state()
    assert len(committed["marks"])==len(before["marks"])+2 and committed["marks"][-1]==patch
    assert window.undo() and state()["marks"]==before["marks"] and state()["region"]==before["region"]
    assert window.redo() and state()["marks"]==committed["marks"] and state()["region"]==committed["region"]
    assert state()["document"]==committed["document"]
    # Real archive owner in disposable XDG data; separate process open,
    # then a new QML document owner admits the exact cold raster record.
    archive=Path(__file__).resolve().parents[2]/"scripts/soul/canvas_archive.py"
    env=dict(os.environ,XDG_DATA_HOME=str(Path(d)/"archive"))
    def call(req):
        proc=subprocess.run([sys.executable,"-B",str(archive)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True)
        result=json.loads(proc.stdout);assert result["ok"],result;return result
    saved=call({"operation":"save","source":None,"document":committed["document"]})["entry"]
    cold=call({"operation":"open","ref":saved["ref"]})["entry"]
    assert cold["document"]==committed["document"]
    assert json.loads(window.openCold(json.dumps(cold)))==committed["marks"]
    print("SOUL_CONTOUR_MESH_NATIVE_PASS actual J capture, exact alpha contour handles, pointer nonlinear preview, disconnected ring/hole, reset, apply, undo/redo, exact cold archive")
