"""Actual native Delete clears pigment, never layer identity."""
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
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_delete_pixels_harness.qml").resolve())))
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
    before=layers();data=exported()
    assert px(data,40,40)==(0,0,255,255) and px(data,75,75)==(0,0,255,255)
    assert window.selectPart();QTest.qWait(100);region=state()["region"];clipboard=state()["clipboard"]
    view=find("soulWorkspaceViewport");view.forceActiveFocus();key(Qt.Key_Delete)
    after=layers();assert len(after)==2 and after[0]==before[0] and after[1]["id"]==before[1]["id"] and state()["region"]==region and state()["clipboard"]==clipboard
    erased=exported();assert px(erased,40,40)==(255,0,0,255) and px(erased,75,75)==(0,0,255,255),px(erased,40,40)
    key(Qt.Key_Z,Qt.ControlModifier);assert layers()==before and exported()==data
    key(Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier);assert layers()==after and exported()==erased
    assert window.lock(True);key(Qt.Key_Delete);assert layers()[1]["content"]==after[1]["content"]
    assert window.lock(False) and window.deselect() and window.setMetadata() and window.positionLock(True)
    QTest.qWait(120);beforeWhole=layers();pixelsWhole=exported()
    click("soulLayerEntry_layer-2");assert find("soulPane6List").hasActiveFocus()
    key(Qt.Key_Delete);clear=layers()
    assert clear[0]==beforeWhole[0] and clear[1]==dict(beforeWhole[1],content=[]),clear
    cleared=exported();assert px(cleared,40,40)==(255,0,0,255) and px(cleared,75,75)==(255,0,0,255)
    key(Qt.Key_Z,Qt.ControlModifier);assert layers()==beforeWhole and exported()==pixelsWhole
    field=find("deleteTextInput");field.forceActiveFocus();field.setProperty("cursorPosition",0);key(Qt.Key_Delete)
    assert field.property("text")=="bc" and layers()==beforeWhole
    view.forceActiveFocus();key(Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier);assert layers()==clear and exported()==cleared
    script=Path(__file__).resolve().parents[2]/"scripts/soul/canvas_archive.py"
    with tempfile.TemporaryDirectory() as disk:
        env=dict(os.environ,XDG_DATA_HOME=disk)
        def call(req):return json.loads(subprocess.run([sys.executable,"-B",str(script)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True).stdout)
        snap=json.loads(window.snapshot());saved=call({"operation":"save","source":None,"document":snap})["entry"]
        cold=call({"operation":"open","ref":saved["ref"]})["entry"]
        assert cold["document"]==snap and window.reopen(json.dumps(cold));QTest.qWait(250)
        assert layers()==clear and exported()==cleared
    print("SOUL_CLEAR_PIXELS_NATIVE_PASS actual canvas region Delete, P6 whole clear, exact source/selection/clipboard, position lock respected as content-only, full lock refusal, native text, Undo/Redo and cold")
