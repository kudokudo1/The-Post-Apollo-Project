#!/usr/bin/env python3
"""Actual first-party Credenza name/receipt, native Soul export tiles, real subprocess encoder; isolated Qt transport adapter."""
import os
import json
import subprocess
import tempfile
from pathlib import Path

os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPointF,QObject,Qt,QEvent,QCoreApplication
from PySide6.QtGui import QGuiApplication,QKeyEvent
from PySide6.QtQml import QQmlComponent,QQmlEngine
from PySide6.QtQuick import QQuickItem,QQuickWindow
from PySide6.QtTest import QTest

repo=Path(__file__).resolve().parents[2]
app=QGuiApplication([])
with tempfile.TemporaryDirectory() as scratch:
    temp=Path(scratch);home=temp/"home";home.mkdir()
    (home/"Documents").mkdir()
    (home/"Documents"/"collision.png").write_bytes(b"existing")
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
    property bool stdinEnabled:false
    property string inputText:""
    signal started()
    signal exited(int code,int status)
    onRunningChanged: if(running){starts++;inputText="";if(stdout)stdout.text="";if(stderr)stderr.text="";Qt.callLater(started);}
    function exec(argv) { if(running) throw Error("overlapping process");
        command=argv;running=true; }
    function write(value){inputText+=value;}

    function stdoutClosed(value) { stdout.text=value; stdout.streamFinished(); }
    function stderrClosed(value) { stderr.text=value; stderr.streamFinished(); }
    function finish(code) { running=false; exited(code,0); }
}''')
    place=temp/"qs/services/location";place.mkdir(parents=True)
    (place/"qmldir").write_text("module qs.services.location\nsingleton PlaceRegistry 1.0 PlaceRegistry.qml\n")
    (place/"PlaceRegistry.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject{readonly property string storageState:'unavailable';readonly property var effectivePlace:null}\n")
    engine=QQmlEngine();engine.addImportPath(str(temp));component=QQmlComponent(engine)
    qml='''import QtQuick
import QtQuick.Window
import "../../widgets"
import "../../services/files"
import "../../widgets/CredenzaMediaBrowsing.js" as MediaBrowse
import "../../widgets/CredenzaSoulSavePolicy.js" as SavePolicy
Window {
    id:w;width:900;height:700;visible:true;color:"#140d20"
    property var lease:null
    SoulArtboardDraft{id:doc;objectName:"document"}
    SoulCanvasExport{
        id:exporter;objectName:"actualExporter";doc:doc
        destinationPicker:(spec,accepted,canceled)=>{
            if(w.lease)return false;
            w.lease={spec,accepted,canceled};
            if(!provider.scanLoading)provider.refreshBrowse();
            return true;
        }
    }
    FileService{id:provider;objectName:"actualProvider";shelfUnifiedBrowse:true;measureDirectoryWitness:true
        shelfMediaBrowse:MediaBrowse.allowed(currentDir,homeDir,"")
    }
    CredenzaExplorerLayout {
        id:browser;objectName:"actualBrowser";anchors.fill:parent;visible:!!w.lease
        fileProvider:provider;filesView:true;unifiedBrowser:true;soulImagePicker:!!w.lease
        soulImagePickerPurpose:"save";soulSaveSpec:w.lease?.spec??null
        onSoulSaveChosen:name=>{
            const q=w.lease,d=SavePolicy.destination(q.spec,name,provider);
            if(d){w.lease=null;q.accepted(d);}
        }
        onSoulImageCanceled:{const q=w.lease;w.lease=null;q.canceled();}
    }
    SoulCanvasExportDialog{
        id:dialog;anchors.centerIn:parent;width:350;height:500;visible:!w.lease
        doc:doc;canvas:null;exporter:exporter
    }
    function prep(){
        return doc.spawnCanvas(0,0,64,64,{dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:"#123456"},"Native proof")
            &&doc.beginStroke(15,15,"#ff0000",8,100,"pen")&&doc.appendStroke(25,15)&&doc.commitStroke();
    }
    function repeatSave(){
        return doc.beginStroke(30,30,"#00ff00",8,100,"pen")&&doc.commitStroke()&&exporter.saveKnown(null);
    }
    function snapshot(){return JSON.stringify(doc.exportSnapshot(doc.selectedId));}
    function receipt(){return JSON.stringify(exporter.fileTarget());}
}
'''
    component.setData(qml.encode(),QUrl.fromLocalFile(str(repo/"tests/fixtures/SoulCredenzaSaveFixture.qml")))
    assert component.isReady(),component.errorString()
    w=component.create();assert w;QTest.qWait(150)
    provider=w.findChild(QObject,"actualProvider");browser=w.findChild(QObject,"actualBrowser")
    exporter=w.findChild(QObject,"actualExporter");scan=provider.findChild(QObject,"fileServiceBrowseProcess")
    worker=exporter.findChild(QObject,"soulCanvasExportProcess")
    assert scan is not None and worker is not None
    def visual(item,name):
        if item.objectName()==name and item.isVisible():return item
        for child in item.childItems():
            match=visual(child,name)
            if match:return match
    def find(name):
        result=visual(w.contentItem(),name);assert result is not None,name;return result
    def click(name):
        i=find(name);p=i.mapToScene(QPointF(i.width()/2,i.height()/2)).toPoint()
        assert 0<=p.x()<w.width() and 0<=p.y()<w.height(),(name,p)
        QTest.mouseClick(w,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(100)
    def listing():
        assert scan.property("running")
        r=subprocess.run(scan.property("command").toVariant(),env=dict(os.environ,HOME=str(home)),capture_output=True,check=True)
        scan.stdoutClosed(r.stdout.decode());scan.stderrClosed(r.stderr.decode());scan.finish(r.returncode);QTest.qWait(200)
    def render():
        for i in range(200):
            QTest.qWait(30)
            if worker.property("inputText").endswith('{"end":true}\n'):break
        assert worker.property("inputText").endswith('{"end":true}\n'),exporter.property("notice")
        assert exporter.property("committing") and not exporter.property("canCancel")
        r=subprocess.run(worker.property("command").toVariant(),input=worker.property("inputText"),text=True,capture_output=True)
        worker.stdoutClosed(r.stdout);worker.finish(r.returncode);QTest.qWait(100)
        assert r.returncode==0,r.stdout
    def name(value):
        click("shelfSoulSaveName")
        QTest.keyClick(w,Qt.Key_A,Qt.ControlModifier)
        for ch in value:
            QCoreApplication.sendEvent(w,QKeyEvent(QEvent.KeyPress,ord(ch.upper()) if ch.isalpha() else ord(ch),Qt.NoModifier,ch))
            QCoreApplication.sendEvent(w,QKeyEvent(QEvent.KeyRelease,ord(ch.upper()) if ch.isalpha() else ord(ch),Qt.NoModifier,ch))
        QTest.qWait(100)
    assert w.prep()
    before=w.snapshot()
    click("soulExportWithBackground")
    assert exporter.property("choosing") and worker.property("starts")==0
    listing()
    assert find("shelfSoulSaveName").property("text")=="Native proof.png"
    click("shelfSoulImageCancel");assert not exporter.property("busy") and worker.property("starts")==0
    assert exporter.property("notice")=="SAVE CANCELLED" and w.snapshot()==before
    click("soulExportWithBackground");listing()
    index=next(i for i,row in enumerate(browser.property("rows").toVariant()) if row["name"]=="Documents")
    click("shelfFile_"+str(index));click("shelfOpenFolder");listing()
    assert browser.property("currentPath")==str(home/"Documents")
    name("collision.png");assert not find("shelfSoulSaveNew").property("available")
    assert "FILE EXISTS" in browser.property("soulSaveHint")
    name("wrong.jpg");assert not find("shelfSoulSaveNew").property("available")
    name("art");assert find("shelfSoulSaveNew").property("available")
    click("shelfSoulSaveNew");assert not exporter.property("choosing") and worker.property("starts")==1
    render();assert exporter.property("notice").startswith("SAVED FILE //")
    from PIL import Image
    saved=home/"Documents"/"art.png"
    with Image.open(saved) as image:
        assert image.size==(64,64) and image.getpixel((0,0))==(18,52,86,255)
        assert image.getpixel((20,15))[0]>230
    assert w.snapshot()==before
    receipt=json.loads(w.receipt());assert receipt["path"]==str(saved) and receipt["background"]=="paper"
    assert (home/"Documents"/"collision.png").read_bytes()==b"existing"
    assert w.repeatSave();assert not exporter.property("choosing")
    render();assert json.loads(w.receipt())["path"]==str(saved) and json.loads(w.receipt())["sha256"]!=receipt["sha256"]
    assert not w.property("lease")
    w.close()
print("SOUL_CREDENZA_SAVE_NATIVE_PASS actual background pointer, name/format/current-folder receipt, no worker on Cancel, real PNG bytes, no overwrite, known Save no picker")
