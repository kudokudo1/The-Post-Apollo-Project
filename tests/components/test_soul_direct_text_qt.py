"""Native click-first direct text layer, edit/history and cold archive."""
import os,tempfile,base64,json,sys,subprocess
from io import BytesIO
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPointF,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickWindow,QQuickItem
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest
from PIL import Image
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"scripts/soul"))
import canvas_archive as owner
from PySide6.QtCore import QCoreApplication,QEvent
from PySide6.QtGui import QKeyEvent
app=QGuiApplication([]);engine=QQmlApplicationEngine()
with tempfile.TemporaryDirectory() as tmp:
    d=Path(tmp);os.environ["XDG_DATA_HOME"]=tmp+"/data"
    # No astronomical subprocess is used. The actual drawing/coverage sampler
    # is unchanged; Python invokes the exact same print archive child command.
    q=d/"Quickshell";q.mkdir();(q/"qmldir").write_text("module Quickshell\nsingleton Quickshell 1.0 Quickshell.qml\n")
    (q/"Quickshell.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject {function shellPath(p){return p;}}\n")
    io=q/"Io";io.mkdir();(io/"qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nStdioCollector 1.0 StdioCollector.qml\n")
    (io/"Process.qml").write_text("import QtQuick\nQtObject{property bool running:false;property bool stdinEnabled:false;property var command;property var stdout;signal started();signal exited(int code);onRunningChanged:if(running)throw 'unexpected sky process';function write(v){throw 'unexpected sky write'}}\n")
    (io/"StdioCollector.qml").write_text("import QtQuick\nQtObject{property string text:''}\n")
    engine.addImportPath(tmp);engine.addImportPath(str(Path(__file__).resolve().parents[1]/"fixtures"/"qt-imports"))
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_direct_text_harness.qml").resolve())))
    assert engine.rootObjects();win=engine.rootObjects()[0];QTest.qWait(350)
    def find(name):
        todo=[win.contentItem()]
        while todo:
            i=todo.pop()
            if i.objectName()==name:return i
            todo.extend(i.childItems())
        raise AssertionError(name)

    assert win.createBoard() and win.inkExisting()
    win.prepare();QTest.qWait(500)
    def click_doc(x,y):
        b=find("soulArtboard_"+win.property("boardId"));v=find("soulWorkspaceViewport")
        z=v.property("paintZoom")
        p=b.mapToScene(QPointF(x*z+b.property("docLeft")-b.x(),y*z+b.property("docTop")-b.y())).toPoint()
        assert 0<=p.x()<win.width() and 0<=p.y()<win.height(),p
        QTest.mouseClick(win,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(150)
    def type_text(value):
        i=find("soulInlineTextInput");assert i.hasActiveFocus() and win.property("guarded")
        for c in value:QCoreApplication.sendEvent(win,QKeyEvent(QEvent.KeyPress,ord(c.upper()),Qt.NoModifier,c))
        QTest.qWait(100);return i
    def layers():return win.property("layers").toVariant()
    assert len(layers())==1
    original=layers()
    click_doc(110,100);assert win.property("pending") and len(layers())==1
    s=win.property("session").toVariant()
    assert abs(s["x"]-110)<1 and abs(s["y"]-100)<1,s
    QTest.keyClick(win,Qt.Key_Return,Qt.ControlModifier);QTest.qWait(100);assert win.property("pending") and layers()==original
    QTest.keyClick(win,Qt.Key_Escape);QTest.qWait(100);assert not win.property("pending") and layers()==original
    click_doc(110,100);i=type_text("Hello")
    assert i.property("text")=="Hello" and layers()==original
    QTest.keyClick(win,Qt.Key_Z,Qt.ControlModifier);QTest.qWait(100)
    assert i.property("text")!="Hello" and layers()==original
    QTest.keyClick(win,Qt.Key_A,Qt.ControlModifier);type_text("Hello")
    QTest.keyClick(win,Qt.Key_Return,Qt.ControlModifier);QTest.qWait(180)
    assert not win.property("pending")
    first=layers();assert len(first)==2 and first[0]==original[0]
    text=first[1]["content"][0];assert text["kind"]=="text" and text["text"]=="Hello" and text["ink"]["hex"]=="#ff1234"
    assert win.undo() and layers()==original
    assert win.redo() and layers()==first
    QTest.qWait(180)
    content=find("soulSceneArtworkComposite_"+win.property("boardId"))
    for _ in range(100):
        if content.property("sampleReady"):break
        QTest.qWait(30)
    grab=content.grabToImage();QTest.qWait(180);im=grab.image()
    assert sum(1 for y in range(im.height()) for x in range(im.width()) if (c:=im.pixelColor(x,y)).red()>180 and c.green()<80 and c.blue()<100 and c.alpha()>100)>10
    assert win.rotate();QTest.qWait(150);click_doc(112,102)
    i=find("soulInlineTextInput");assert i.hasActiveFocus() and i.property("text")=="Hello",(i.hasActiveFocus(),i.property("text"),win.property("session").toVariant())
    QTest.keyClick(win,Qt.Key_End);type_text("!")
    assert layers()==first
    QTest.keyClick(win,Qt.Key_Return,Qt.ControlModifier);QTest.qWait(180)
    edited=layers();assert len(edited)==2 and edited[1]["content"][0]["text"]=="Hello!"
    assert edited[1]["content"][0]["id"]==text["id"]
    assert win.undo() and layers()==first
    assert win.redo() and layers()==edited
    click_doc(280,170);i=type_text("cancel me");QTest.keyClick(win,Qt.Key_Escape);QTest.qWait(100)
    assert not win.property("pending") and layers()==edited
    click_doc(280,170);i=type_text("Second")
    QTest.keyClick(win,Qt.Key_Return,Qt.ControlModifier);QTest.qWait(180)
    final=layers();assert len(final)==3 and final[2]["content"][0]["text"]=="Second"
    doc=json.loads(win.snapshot());saved=owner.run({"operation":"save","source":None,"document":doc})
    opened=owner.run({"operation":"open","ref":saved["entry"]["ref"]})
    assert opened["entry"]["document"]==doc and win.reopen(json.dumps(opened["entry"]),json.dumps(opened["assetSources"]))
    QTest.qWait(300);assert layers()==final
    win.prepare();QTest.qWait(200);click_doc(112,102)
    i=find("soulInlineTextInput");assert i.hasActiveFocus() and i.property("text")=="Hello!"
    QTest.keyClick(win,Qt.Key_Escape);QTest.qWait(100)
    assert layers()==final
    print("SOUL_DIRECT_TEXT_NATIVE_PASS actual click art point, inline typing, dedicated editable layers, cancel, exact Undo/Redo and cold edit")
