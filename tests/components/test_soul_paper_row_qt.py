"""Actual nonpaintable Paper row, color editor and cold visibility."""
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
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_paper_row_harness.qml").resolve())))
    assert engine.rootObjects();window=engine.rootObjects()[0];QTest.qWait(250)
    def find(name):
        items=[window.contentItem()]
        while items:
            i=items.pop()
            if i.objectName()==name:return i
            items.extend(i.childItems())
        raise AssertionError(name)





    import base64,subprocess,sys
    def state():return json.loads(window.state())
    def layers():return state()["layers"]
    def key(k,mods=Qt.NoModifier):QTest.keyClick(window,k,mods);QTest.qWait(130)
    def click(name):
        i=find(name);p=i.mapToScene(QPointF(i.width()/2,i.height()/2)).toPoint()
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(120)
    def exported():
        assert window.exportImage()
        for _ in range(160):
            QTest.qWait(35)
            v=window.property("exportTile")
            if v:
                return base64.b64decode(v.toVariant()["rgba"])
        raise AssertionError(window.property("error"))
    def px(data,x,y):return tuple(data[(y*120+x)*4:(y*120+x)*4+4])
    assert window.prep();QTest.qWait(300)
    before=layers();selection=state()["selected"];transparent=exported()
    def typeHex(value):
        click("soulPaperPropertiesHex");QTest.keyClick(window,Qt.Key_A,Qt.ControlModifier)
        for char in value:
            QCoreApplication.sendEvent(window,QKeyEvent(QEvent.KeyPress,ord(char.upper()),Qt.NoModifier,char));QCoreApplication.sendEvent(window,QKeyEvent(QEvent.KeyRelease,ord(char.upper()),Qt.NoModifier,char))
        QTest.qWait(50)
        assert find("soulPaperPropertiesHex").property("text").lower()==value.lower()
    def screenPixel():
        QTest.qWait(150);return window.grabWindow().pixelColor(window.paperPoint().toPoint()).name()
    click("soulPaperGear");assert find("soulPaperPropertiesHex").isVisible();typeHex("#123456");click("soulPaperPropertiesApply")
    assert state()["paper"]=="#123456" and state()["paperMemory"]=="#123456",state()
    assert screenPixel()=="#123456" and exported()==transparent and layers()==before and state()["selected"]==selection
    assert find("soulNavigatorPaper").isVisible() and find("soulNavigatorPaper").property("color").name()=="#123456"
    click("soulPaperVisibility");assert state()["paper"] is None and state()["paperMemory"]=="#123456" and screenPixel()!="#123456"
    view=find("soulWorkspaceViewport");view.forceActiveFocus();key(Qt.Key_Z,Qt.ControlModifier);assert state()["paper"]=="#123456" and screenPixel()=="#123456"
    key(Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier);assert state()["paper"] is None
    script=Path(__file__).resolve().parents[2]/"scripts/soul/canvas_archive.py"
    with tempfile.TemporaryDirectory() as disk:
        env=dict(os.environ,XDG_DATA_HOME=disk)
        def call(req):return json.loads(subprocess.run([sys.executable,"-B",str(script)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True).stdout)
        snap=json.loads(window.snapshot());saved=call({"operation":"save","source":None,"document":snap})["entry"]
        cold=call({"operation":"open","ref":saved["ref"]})["entry"]
        assert cold["document"]==snap and window.reopen(json.dumps(cold));QTest.qWait(250)
        assert state()["paper"] is None and state()["paperMemory"]=="#123456"
    click("soulPaperVisibility");assert state()["paper"]=="#123456" and layers()==before and exported()==transparent
    click("soulPaperGear");typeHex("#abcdef");click("soulPaperPropertiesCancel");assert state()["paper"]=="#123456"
    print("SOUL_PAPER_ROW_NATIVE_PASS actual color/visibility, rendered canvas/Navigator, artwork alpha untouched, selection stable, Undo/Redo, cold hidden swatch and Cancel")
