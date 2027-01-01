#!/usr/bin/env python3
"""Actual Qt Media Places, FileService and descriptor reader; explicit process boundary."""
import os
import json
import subprocess
import tempfile
from pathlib import Path

os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPointF,QObject,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlComponent,QQmlEngine
from PySide6.QtQuick import QQuickItem,QQuickWindow
from PySide6.QtTest import QTest

repo=Path(__file__).resolve().parents[2]
app=QGuiApplication([])
with tempfile.TemporaryDirectory() as scratch:
    temp=Path(scratch);home=temp/"home";home.mkdir()
    for name in ("Music","Videos","Private"):(home/name).mkdir()
    (home/"Music/track.mp3").write_bytes(b"fixture")
    (home/"Videos/edit.mp4").write_bytes(b"fixture")
    (home/"Private/ignored.mp3").write_bytes(b"fixture")
    # Quickshell is unavailable in this cloud native Qt environment. Keep the
    # actual FileService, helper subprocess, and all real visual controls;
    # explicitly simulate only process signal delivery/ordering.
    qs=temp/"Quickshell";io=qs/"Io";io.mkdir(parents=True)
    (qs/"qmldir").write_text("module Quickshell\nScope 1.0 Scope.qml\nsingleton Quickshell 1.0 Quickshell.qml\n")
    (qs/"Scope.qml").write_text("import QtQuick\nItem { width:0; height:0 }\n")
    (qs/"Quickshell.qml").write_text('pragma Singleton\nimport QtQuick\nQtObject { function env(key) { return key==="HOME"?'+json.dumps(str(home))+':"" } function shellPath(path) { return '+json.dumps(str(repo)+'/')+'+path } function execDetached(command) {} }\n')
    (io/"qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nStdioCollector 1.0 StdioCollector.qml\n")
    (io/"StdioCollector.qml").write_text('import QtQuick\nQtObject { property string text:""; signal streamFinished() }\n')
    (io/"Process.qml").write_text('''import QtQuick
QtObject {
    id: p
    property bool running:false
    property var command:[]
    property var stdout:null
    property var stderr:null
    property int starts:0
    signal exited(int code,int status)
    function exec(argv) { if(running) throw Error("overlapping process");
        command=argv; starts++; if(stdout)stdout.text=""; if(stderr)stderr.text="";
        running=true; }
    function stdoutClosed(value) { stdout.text=value; stdout.streamFinished(); }
    function stderrClosed(value) { stderr.text=value; stderr.streamFinished(); }
    function finish(code) { running=false; exited(code,0); }
}''')
    engine=QQmlEngine();engine.addImportPath(str(temp));component=QQmlComponent(engine)
    qml='''import QtQuick
import QtQuick.Window
import "../../widgets"
import "../../services/files"
Window {
    id:window; width:900; height:550; visible:true;color:"#08040f"
    property bool mediaOpen:true
    property alias provider:provider
    property alias explorer:explorer
    FileService { id:provider; objectName:"actualFileProvider";shelfMediaBrowse:true }
    CredenzaExplorerLayout { id:explorer;objectName:"actualMediaLayout";anchors.fill:parent
        visible:window.mediaOpen;fileProvider:provider;filesView:false }
    Component.onCompleted:provider.refreshBrowse()
}'''
    component.setData(qml.encode(),QUrl.fromLocalFile(str(repo/"tests/fixtures/CredenzaMediaNavigationFixture.qml")))
    assert component.isReady(),component.errorString()
    w=component.create();assert w;QTest.qWait(150)
    provider=w.findChild(QObject,"actualFileProvider");layout=w.findChild(QObject,"actualMediaLayout")
    process=provider.findChild(QObject,"fileServiceBrowseProcess")
    assert process is not None
    def wait(ms=65):QTest.qWait(ms)
    def current():return provider.property("currentDir")
    def busy():return provider.property("scanLoading")
    def pending():return layout.property("pendingMediaPlace")
    def starts():return process.property("starts")
    def visit(name):return str(home/name)
    def path_history():return layout.property("history").toVariant()
    def visual(item,name):
        if item.objectName()==name and item.isVisible():return item
        for child in item.childItems():
            match=visual(child,name)
            if match:return match
    def click(name):
        item=visual(w.contentItem(),name);assert item,name
        p=item.mapToScene(QPointF(item.width()/2,item.height()/2)).toPoint()
        QTest.mouseClick(w,Qt.LeftButton,Qt.NoModifier,p);wait()
    def place(name):
        if layout.property("compactLayout"):
            if layout.property("compactPane")!="places":click("shelfPane_places")
        item=visual(w.contentItem(),"shelfPlace_"+name);assert item is not None
        assert item.property("available"),(name,busy(),pending())
        click("shelfPlace_"+name)
    def pipe_close():
        argv=process.property("command").toVariant()
        r=subprocess.run(argv,env=dict(os.environ,HOME=str(home)),capture_output=True,check=False,timeout=5)
        process.stdoutClosed(r.stdout.decode("utf-8"));wait(30)
        assert busy() and process.property("running"),"stdout must not retire scan"
        process.stderrClosed(r.stderr.decode("utf-8"));wait(30)
        assert busy() and process.property("running"),"stderr must not retire scan"
        return r.returncode
    def exit_scan(code):
        process.finish(code);wait(90)
    def finish_scan():
        code=pipe_close();exit_scan(code);return code
    assert busy() and starts()==1
    finish_scan();assert not busy() and provider.property("browseRowsDirectory")==str(home)
    assert visual(w.contentItem(),"shelfPlace_Music") and visual(w.contentItem(),"shelfPlace_Videos")
    for width in (900,520,900):
        w.setWidth(width);wait()
        # New Music scan is in-flight. Click Videos while stdout is already
        # closed but the process is still alive; it must not be rejected.
        place("Music");assert current()==visit("Music") and busy()
        code=pipe_close();before=starts()
        place("Videos");assert pending()==visit("Videos") and current()==visit("Music")
        assert starts()==before
        assert "Videos" in layout.property("browseStatus")
        # Repeated same intent does not enqueue or append duplicate history.
        place("Videos");assert starts()==before
        exit_scan(code);assert current()==visit("Videos") and busy() and starts()==before+1
        assert not pending()
        finish_scan();assert not busy() and provider.property("browseRowsDirectory")==visit("Videos")
        assert any(row["name"]=="edit.mp4" for row in layout.property("rows").toVariant())
        assert path_history()[-2:]==[visit("Music"),visit("Videos")]
        place("Home");finish_scan();assert current()==str(home)
    # Supersede pending Videos with Home, then reselect current Music
    # to cancel the pending request; no phantom history.
    place("Music");before=starts();place("Videos");place("Home");assert pending()==str(home)
    place("Music");assert pending()==""
    finish_scan();assert current()==visit("Music") and starts()==before
    # Explicit queue survives a failed prior read, but closing the view
    # cancels it; opening again never replays a hidden user intent.
    place("Videos");place("Music");assert pending()==visit("Music")
    process.stdoutClosed("");process.stderrClosed("synthetic failure");exit_scan(65)
    assert current()==visit("Music") and busy();finish_scan()
    place("Videos");place("Home");assert pending()==str(home)
    w.setProperty("mediaOpen",False);wait();assert pending()==""
    finish_scan();w.setProperty("mediaOpen",True);wait()
    assert current()==visit("Videos") and provider.property("browseRowsDirectory")==visit("Videos")
    assert visit("Private") not in path_history()
    # Provider is independently fail-closed against a direct busy entry.
    place("Music");before=starts();history=path_history()
    assert not provider.enterDirectory({"isDir":True,"path":visit("Videos")})
    assert current()==visit("Music") and starts()==before and path_history()==history
    finish_scan()
    w.close()
print("SHELF_MEDIA_NAV_NATIVE_PASS actual compact/wide pointer, helper listings, separate pipe/exit receipt, supersession/cancel/failure and history")
