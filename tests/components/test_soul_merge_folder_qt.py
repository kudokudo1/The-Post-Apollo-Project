"""Actual native folder merge and correction visible copy."""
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
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_merge_folder_harness.qml").resolve())))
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
    def exported(copy=False):
        assert (window.exportCopy() if copy else window.exportImage())
        for _ in range(160):
            QTest.qWait(35)
            v=window.property("exportTile")
            if v:
                return base64.b64decode(v.toVariant()["rgba"])
        raise AssertionError(window.property("error"))
    def px(data,x,y):return tuple(data[(y*120+x)*4:(y*120+x)*4+4])
    assert window.prep() and window.prepFolder();QTest.qWait(350)
    folder=window.property("folderId");click("soulFolderEntry_"+folder)
    before=state();data=exported();assert len(before["folders"])==1 and len(before["layers"])==4
    def plan(mode):return json.loads(window.plan(mode))
    def waitmerge():
        for _ in range(200):
            QTest.qWait(35)
            if not view.property("mergeJob") and not view.property("sampleBinding"):return
        raise AssertionError(state()["notice"])
    view=find("soulWorkspaceViewport")
    assert plan("selected")["ok"],plan("selected")
    key(Qt.Key_E,Qt.ShiftModifier|Qt.AltModifier);waitmerge();after=state()
    assert len(after["layers"])==2 and not after["folders"],after["notice"]
    observed=exported();assert max(abs(a-b) for a,b in zip(data,observed))<=1,(px(data,40,40),px(observed,40,40),px(data,60,60),px(observed,60,60))
    key(Qt.Key_Z,Qt.ControlModifier);restored=state();assert restored["layers"]==before["layers"] and restored["folders"]==before["folders"] and exported()==data
    assert view.mergeLayers("visible-copy",None);waitmerge();copyState=state();assert len(copyState["layers"])==5 and copyState["layers"][:-1]==before["layers"] and copyState["folders"]==before["folders"];assert max(abs(a-b) for a,b in zip(data,exported(True)))<=1
    key(Qt.Key_Z,Qt.ControlModifier);assert state()["layers"]==before["layers"]
    assert window.groupMode("pass-through");assert not plan("selected")["ok"]
    assert window.groupMode("normal") and window.hideChild(True);assert not plan("selected")["ok"]
    assert window.hideChild(False) and plan("selected")["ok"]
    assert view.mergeLayers("visible",None);waitmerge();merged=state()
    assert len(merged["layers"])==1 and max(abs(a-b) for a,b in zip(data,exported()))<=1,merged["notice"]
    final=exported();script=Path(__file__).resolve().parents[2]/"scripts/soul/canvas_archive.py"
    with tempfile.TemporaryDirectory() as disk:
        env=dict(os.environ,XDG_DATA_HOME=disk)
        def call(req):return json.loads(subprocess.run([sys.executable,"-B",str(script)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True).stdout)
        snap=json.loads(window.snapshot());saved=call({"operation":"save","source":None,"document":snap})["entry"]
        cold=call({"operation":"open","ref":saved["ref"]})["entry"]
        assert cold["document"]==snap and window.reopen(json.dumps(cold));QTest.qWait(250)
        assert layers()==merged["layers"] and exported()==final
    print("SOUL_FOLDER_MERGE_NATIVE_PASS actual Shift+Alt+E isolated Normal folder and correction, exact composite, Undo, visible copy original records")
