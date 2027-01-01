"""Native actual Soul mouse commit; inspect every immediately rendered frame."""
import os,tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPointF,QEvent,Qt,QCoreApplication
from PySide6.QtGui import QGuiApplication,QMouseEvent
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow,QQuickItem
from PySide6.QtTest import QTest
import shiboken6
ROOT=Path(__file__).resolve().parents[2]
app=QGuiApplication([])
with tempfile.TemporaryDirectory() as t:
    q=Path(t)/"Quickshell";q.mkdir()
    (q/"qmldir").write_text("module Quickshell\nsingleton Quickshell 1.0 Quickshell.qml\n")
    (q/"Quickshell.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject{function shellPath(p){return p}}\n")
    io=q/"Io";io.mkdir()
    (io/"qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nStdioCollector 1.0 StdioCollector.qml\n")
    (io/"Process.qml").write_text("import QtQuick\nQtObject{property bool running:false;property var command;property bool stdinEnabled:false;property var stdout;signal started();signal exited(int code);function write(s){throw 'no process'}}\n")
    (io/"StdioCollector.qml").write_text("import QtQuick\nQtObject{property string text:''}\n")
    engine=QQmlApplicationEngine();engine.addImportPath(t);engine.addImportPath(str(ROOT/"tests/fixtures/qt-imports"))
    engine.load(QUrl.fromLocalFile(str(ROOT/"tests/components/soul_commit_frame_harness.qml")))
    assert engine.rootObjects()
    win=engine.rootObjects()[0];QTest.qWait(150);assert win.setup()
    def find(name):
        q=[win.contentItem()]
        while q:
            i=q.pop()
            if i.objectName()==name:return i
            q.extend(i.childItems())
        raise AssertionError(name)
    def ready():
        for _ in range(160):
            if find("soulSceneArtworkComposite_"+win.property("boardId")).property("sampleReady"):return
            QTest.qWait(25)
        raise AssertionError("artwork not ready")
    def pt(x,y):return win.screenAt(x,y)
    def pixel(shot,x,y):
        p=pt(x,y).toPoint();return shot.pixelColor(p.x(),p.y()).getRgb()
    def event(kind,x,y,button,buttons):
        p=pt(x,y);ev=QMouseEvent(kind,p,p,QPointF(win.mapToGlobal(p.toPoint())),button,buttons,Qt.KeyboardModifier.NoModifier)
        QCoreApplication.sendEvent(win,ev)
    L=Qt.MouseButton.LeftButton;N=Qt.MouseButton.NoButton
    def exercise(label,y):
        ready();QTest.qWait(100)
        layer=find("soulArtboardLayer_layer-1");image=find("soulArtboardImage_9c34d5e3dd8d9bc47c7bc83a6ba6f76c3c35dcee958b0811f4f5551e92c9166d")
        before=win.grabWindow();red=pixel(before,34,34);green=pixel(before,75,60)
        assert red[0]>180 and red[1]<100 and green[1]>150,(label,red,green)
        count=win.property("marks")
        event(QEvent.Type.MouseButtonPress,20,y,L,L);QTest.qWait(15)
        event(QEvent.Type.MouseMove,45,y,N,L);QTest.qWait(30)
        event(QEvent.Type.MouseMove,65,y,N,L);QTest.qWait(40)
        assert win.property("pending"),label
        ready();QTest.qWait(30);ink=pixel(win.grabWindow(),45,y)
        assert ink!=pixel(before,45,y),(label,"preview not visible",ink)
        event(QEvent.Type.MouseButtonRelease,65,y,L,N)
        frames=[]
        for i in range(12):
            QTest.qWait(1 if i==0 else 10)
            shot=win.grabWindow();frames.append((pixel(shot,34,34),pixel(shot,75,60),pixel(shot,45,y)))
        print(label,len(frames),"commit frames; retained layer and image",shiboken6.isValid(layer),shiboken6.isValid(image),flush=True)
        assert all(max(abs(a-b) for a,b in zip(r,red))<8 and max(abs(a-b) for a,b in zip(g,green))<8 and max(abs(a-b) for a,b in zip(p,ink))<12 for r,g,p in frames),(label,"background flash",frames)
        assert shiboken6.isValid(layer) and shiboken6.isValid(image) and find("soulArtboardLayer_layer-1")==layer, (label,"untouched delegate destroyed")
        ready();assert win.property("marks")>count and not win.property("pending"),label
        final_count=win.property("marks")
        assert win.undo();ready();QTest.qWait(80)
        assert win.property("marks")==count and pixel(win.grabWindow(),34,34)==red
        assert win.redo();ready();QTest.qWait(80)
        assert win.property("marks")==final_count and pixel(win.grabWindow(),34,34)==red
    exercise("normal",88)
    assert win.rotate();exercise("rotated",100)
    assert win.blend();exercise("rotated-blended",112)
    assert win.raster();exercise("raster",80)
    old=find("soulArtboardLayer_layer-1")
    assert win.newBlank();ready();QTest.qWait(100)
    assert not shiboken6.isValid(old),"old board delegate retained into new board"
    assert not (pixel(win.grabWindow(),34,34)[0]>180 and pixel(win.grabWindow(),34,34)[1]<100),"old board image leaked"
    assert win.reopenOriginal();ready();QTest.qWait(100)
    assert pixel(win.grabWindow(),34,34)[0]>180,"original board pixels missing after reopen"
    # Shared miniature/renderer stays mounted while changing between two
    # already blended boards; its old composition must be retired immediately.
    for _ in range(160):
        mirror=find("commitMirrorBlendCompositor")
        if mirror.property("ready"):break
        QTest.qWait(25)
    assert mirror.property("ready")
    assert win.reopenBlank()
    assert find("commitMirrorBlendCompositor")==mirror
    assert mirror.property("outputRevision")==-1 and not mirror.property("ready"),"stale previous-board composite"
    ready();QTest.qWait(100)
    assert not (pixel(win.grabWindow(),34,34)[0]>180 and pixel(win.grabWindow(),34,34)[1]<100)
print("SOUL_COMMIT_FRAME_PASS")
