#!/usr/bin/env python3
"""One actual Qt browser, shared history, ordinary/pinned scan and contextual media controls."""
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
    import wave
    with wave.open(str(home/"Music/track.wav"),"wb") as wav:
        wav.setnchannels(1);wav.setsampwidth(2);wav.setframerate(8000);wav.writeframes(bytes(1600))
    (home/"Music/notes.txt").write_text("ordinary file")
    (home/"Videos/edit.mp4").write_bytes(b"fixture"*10)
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
import "../../widgets/CredenzaMediaBrowsing.js" as MediaBrowse
Window {
    id:window; width:900; height:550; visible:true;color:"#08040f"
    property bool mediaOpen:true
    property alias provider:provider
    property alias explorer:explorer
    property string requested:""
    property var requestRow:null
    property bool writeReady:false
    property bool outletReady:true
    property bool cdReady:true
    property bool dvdReady:true
    property int outletRequests:0
    function selectExact(name){return explorer.selectRow(explorer.rows.find(r=>r.name===name));}
    property string cassetteRoot:""
    FileService { id:provider; objectName:"actualFileProvider";shelfUnifiedBrowse:true;measureDirectoryWitness:true;shelfCassetteRoot:window.cassetteRoot;shelfMediaBrowse:MediaBrowse.allowed(currentDir,homeDir,shelfCassetteRoot) }
    CredenzaExplorerLayout { id:explorer;objectName:"actualMediaLayout";anchors.fill:parent
        visible:window.mediaOpen;fileProvider:provider;filesView:true;unifiedBrowser:true
        mediaCassetteRoot:window.cassetteRoot
        pinnedMediaListing:!provider.scanLoading&&!provider.scanError&&provider.browseRowsDirectory===provider.currentDir&&provider.browseDirectoryIdentity.length===2
        dvdAvailable:window.dvdReady;cdAvailable:window.cdReady;usbAvailable:true;usbConnected:true;fileOutletAvailable:window.outletReady;cassetteAvailable:window.outletReady
        writeCdrVisible:window.writeReady;writeCdrAvailable:window.writeReady
        onCdRequested:row=>{window.requested="cd";window.requestRow=row;window.outletRequests++}
        onDvdRequested:row=>{window.requested="dvd";window.requestRow=row;window.outletRequests++}
        onUsbRequested:row=>{window.requested="usb";window.requestRow=row}
        onWriteCdrRequested:row=>{window.requested="write";window.requestRow=row}
        onFileOutletRequested:row=>{window.requested="file";window.requestRow=row;window.outletRequests++}
        onCassetteRequested:row=>{window.requested="cassette";window.requestRow=row;window.outletRequests++}
    }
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
    def rows():return layout.property("rows").toVariant()
    def path_history():return layout.property("history").toVariant()
    def visual(item,name,only_visible=True):
        if item.objectName()==name and (item.isVisible() or not only_visible):return item
        for child in item.childItems():
            match=visual(child,name,only_visible)
            if match:return match
    def click(name,button=Qt.LeftButton):
        item=visual(w.contentItem(),name);assert item,name
        p=item.mapToScene(QPointF(item.width()/2,item.height()/2)).toPoint()
        QTest.mouseClick(w,button,Qt.NoModifier,p);wait()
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
    assert finish_scan()==0 and provider.property("browseDirectoryIdentity").toVariant()
    assert {r["name"] for r in rows()} >= {"Music","Videos","Private"}
    assert not visual(w.contentItem(),"shelfSwitchView")
    def select(name):
        index=next(i for i,r in enumerate(rows()) if r["name"]==name)
        click("shelfFile_"+str(index))
        assert layout.property("selectedPath")==next(r["path"] for r in rows() if r["name"]==name)
    def available(name,expected):
        item=visual(w.contentItem(),name);assert item is not None,name
        assert item.property("available")==expected,(name,item.property("available"),expected)
    def request(name,kind):
        click(name);assert w.property("requested")==kind,(name,w.property("requested"))
        return w.property("requestRow").toVariant()
    def outlet(route,enabled=True):
        item=visual(w.contentItem(),"shelfSetOutEject");assert item
        assert item.property("available")==enabled,(route,item.property("available"))
        assert layout.property("outletRoute")==route,(route,layout.property("outletRoute"))
        glyph=visual(item,"mediaDeckEjectArtwork");assert glyph and glyph.property("symbol")=="eject"
        assert not any(visual(w.contentItem(),old) for old in ("shelfSetOutFile","shelfSetOutCassette","shelfSetOutCd","shelfSetOutDvd"))
        return item
    def no_alternative():
        before=w.property("outletRequests")
        click("shelfSetOutEject",Qt.RightButton)
        assert w.property("outletRequests")==before
        key=visual(w.contentItem(),"shelfSetOutEject")
        key.forceActiveFocus()
        QTest.keyClick(w,Qt.Key_Menu,Qt.NoModifier);wait()
        QTest.keyClick(w,Qt.Key_F10,Qt.ShiftModifier);wait()
        assert w.property("outletRequests")==before
        assert not visual(w.contentItem(),"shelfSetOutChoices")
        assert not visual(w.contentItem(),"shelfSetOutChoice_file")
    unavailable=outlet("",False)
    before=w.property("outletRequests");click("shelfSetOutEject");assert w.property("outletRequests")==before
    place("Music");assert finish_scan()==0
    select("track.wav");outlet("cd");available("shelfSendOpticalUsb",False)
    if os.environ.get("PA_CREDENZA_EJECT_WIDE"):
        QTest.mouseMove(w,QPointF(1,1).toPoint());wait(180)
        w.grabWindow().save(os.environ["PA_CREDENZA_EJECT_WIDE"])
    row=request("shelfSetOutEject","cd")
    no_alternative()
    # Actual established no-follow media helper admits a real PCM file with
    # the exact native row's identity and observed modified timestamp.
    verify=subprocess.run(["/usr/bin/python3","-B",str(repo/"scripts/media/credenza_media_source.py"),"cd",row["path"],current(),*row["identity"],str(int(row["sizeBytes"])),row["modifiedExact"]],capture_output=True,text=True,check=True)
    assert json.loads(verify.stdout)["format"]=="wav"
    w.setProperty("writeReady",True);wait()
    available("shelfWriteCdr",True);outlet("file");request("shelfWriteCdr","write")
    w.setProperty("writeReady",False);wait();outlet("cd")
    for key,mode in [("shelfViewList",0),("shelfViewGrid",1),("shelfViewGallery",2)]:
        click(key);assert layout.property("viewMode")==mode and layout.property("selectedPath")==row["path"]
        assert current()==visit("Music") and not busy()
    click("shelfViewList");select("track.wav")
    key=outlet("cd");point=key.mapToScene(QPointF(key.width()/2,key.height()/2)).toPoint()
    before=w.property("outletRequests")
    QTest.mousePress(w,Qt.LeftButton,Qt.NoModifier,point);wait()
    assert key.property("pressed")
    assert w.selectExact("notes.txt");wait();outlet("file")
    QTest.mouseRelease(w,Qt.LeftButton,Qt.NoModifier,point);wait()
    assert w.property("outletRequests")==before,"held route must not retarget a changed selection"
    select("track.wav");key=outlet("cd")
    key.forceActiveFocus();QTest.keyClick(w,Qt.Key_Return,Qt.NoModifier);wait()
    assert w.property("outletRequests")==before+1 and w.property("requested")=="cd"
    # Unavailable typed transport still leaves the explicitly announced
    # exact passive carrier if admitted; no admission means no action.
    w.setProperty("cdReady",False);wait();outlet("file")
    w.setProperty("outletReady",False);wait();outlet("",False)
    before=w.property("outletRequests");click("shelfSetOutEject");assert w.property("outletRequests")==before
    w.setProperty("outletReady",True);w.setProperty("cdReady",True);wait();outlet("cd")
    click("shelfViewList");select("notes.txt")
    outlet("file");available("shelfSendOpticalUsb",False)
    request("shelfSetOutEject","file");available("shelfOpenFile",True)
    open_file=visual(w.contentItem(),"shelfOpenFile")
    assert visual(open_file,"openKeyArtwork") and open_file.property("openKey"),"actual selected file Open hardware"
    assert open_file.property("accentColor").name()=="#ed981a"
    assert visual(open_file,"openKeyArtwork").property("horizontal")
    file_caption=visual(open_file,"openActionRenderedCaption",False)
    assert file_caption.property("text")=="OPEN" and not file_caption.isVisible()
    assert open_file.property("accessibleLabel")=="Open the selected ordinary file in its default app"
    click("shelfOpenFile");assert layout.property("fileFeedback")=="OPEN REQUESTED"
    place("Videos");finish_scan();select("edit.mp4")
    outlet("dvd");available("shelfSendOpticalUsb",True)
    request("shelfSetOutEject","dvd");no_alternative();request("shelfSendOpticalUsb","usb")
    place("Home");finish_scan();select("Private");outlet("cassette");request("shelfSetOutEject","cassette")
    open_folder=visual(w.contentItem(),"shelfOpenFolder")
    assert visual(open_folder,"openKeyArtwork") and open_folder.property("openKey"),"actual selected folder Open hardware"
    assert open_folder.property("accentColor").name()=="#ed981a"
    assert visual(open_folder,"openKeyArtwork").property("horizontal")
    folder_caption=visual(open_folder,"openActionRenderedCaption",False)
    assert folder_caption.property("text")=="OPEN FOLDER" and not folder_caption.isVisible()
    assert open_folder.property("accessibleLabel")=="Open the selected folder"
    click("shelfOpenFolder");assert current()==visit("Private") and busy()
    argv=process.property("command").toVariant();assert argv[0]=="find",argv
    code=pipe_close();before=starts();place("Music")
    assert pending()==visit("Music") and starts()==before
    exit_scan(code);assert current()==visit("Music") and starts()==before+1
    finish_scan()
    click("shelfBack");finish_scan();assert current()==visit("Private")
    assert provider.property("browseDirectoryIdentity").toVariant()==[]
    assert provider.property("measuredDirectoryIdentity").toVariant()
    select("ignored.mp3");outlet("file");available("shelfSendOpticalUsb",False)
    assert available("shelfOpenFile",True) is None
    request("shelfSetOutEject","file")
    assert path_history()[-3:]==[str(home),visit("Private"),visit("Music")]
    # An explicitly inserted verified cassette root enables the existing
    # pinned path, without granting the same audio elsewhere.
    w.setProperty("cassetteRoot",visit("Private"));wait()
    assert layout.goExternal(visit("Private")) and busy();finish_scan()
    select("ignored.mp3");outlet("cd")
    w.setWidth(390);wait();click("shelfPane_details");wait()
    if os.environ.get("PA_CREDENZA_EJECT_COMPACT"):
        QTest.mouseMove(w,QPointF(1,1).toPoint());wait(180)
        w.grabWindow().save(os.environ["PA_CREDENZA_EJECT_COMPACT"])
    for name in ("shelfSetOutEject","shelfSendOpticalUsb"):
        assert visual(w.contentItem(),name),name
    w.close()
print("CREDENZA_UNIFIED_NATIVE_PASS single listing/history, list/grid/gallery selection, ordinary file vs pinned media receipt, actual PCM admission, single PX-5 Eject routes; automatic carrier, no alternate popup, held-selection refusal, keyboard, separate write/USB")
