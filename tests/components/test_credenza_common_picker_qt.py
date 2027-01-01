"""Actual common attachment ingress, Credenza lease functions, native browser and scanner."""
import os,json,subprocess,tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPointF,QObject,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlComponent,QQmlEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest
repo=Path(__file__).resolve().parents[2]
source=(repo/"widgets/CredenzaW.qml").read_text()
lease=source[source.index("    property var soulImagePick:null"):source.index("    function openOrdinaryDirectory(")]
app=QGuiApplication([])
with tempfile.TemporaryDirectory() as scratch:
    temp=Path(scratch);home=temp/"home";home.mkdir()
    (home/"Documents").mkdir()
    (home/"alpha #.txt").write_text("fixture")
    (home/"beta.png").write_bytes(b"fixture")
    (home/"gamma.txt").write_text("fixture")
    (home/"song.mp3").write_bytes(b"synthetic selection only")
    (home/"note.md").write_text("# Private fixture note")
    (home/"statement.csv").write_text("Date,Description,Amount\n2026-01-01,Fixture,-12.34\n")
    (home/"linked.txt").symlink_to(home/"gamma.txt")
    (home/"Documents"/"inside.txt").write_text("fixture")
    qs=temp/"Quickshell";io=qs/"Io";io.mkdir(parents=True)
    (qs/"qmldir").write_text("module Quickshell\nScope 1.0 Scope.qml\nsingleton Quickshell 1.0 Quickshell.qml\n")
    (qs/"Scope.qml").write_text("import QtQuick\nItem {width:0;height:0}")
    (qs/"Quickshell.qml").write_text('pragma Singleton\nimport QtQuick\nQtObject { function env(key) { return key==="HOME"?'+json.dumps(str(home))+':"" } function shellPath(path) { return '+json.dumps(str(repo)+'/')+'+path } function execDetached(command) { throw Error("unexpected launch") } }')
    (io/"qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nStdioCollector 1.0 StdioCollector.qml\n")
    (io/"StdioCollector.qml").write_text('import QtQuick\nQtObject {property string text:"";signal streamFinished()}')
    (io/"Process.qml").write_text('''import QtQuick
QtObject {
 id:p
 property bool running:false
 property var command:[]
 property var stdout:null
 property var stderr:null
 property bool stdinEnabled:false
 property string inputText:""
 signal started()
 signal exited(int code,int status)
 onRunningChanged:if(running){if(stdout)stdout.text="";if(stderr)stderr.text="";Qt.callLater(started)}
 function exec(argv){if(running)throw Error("overlap");command=Array.isArray(argv)?argv:argv.command;inputText="";running=true}
 function write(value){inputText+=value}
 function stdoutClosed(value){stdout.text=value;stdout.streamFinished()}
 function stderrClosed(value){stderr.text=value;stderr.streamFinished()}
 function finish(code){running=false;exited(code,0)}
}''')
    place=temp/"qs/services/location";place.mkdir(parents=True)
    (place/"qmldir").write_text("module qs.services.location\nsingleton PlaceRegistry 1.0 PlaceRegistry.qml\n")
    (place/"PlaceRegistry.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject{readonly property string storageState:'unavailable';readonly property var effectivePlace:null}")
    engine=QQmlEngine();engine.addImportPath(str(temp));component=QQmlComponent(engine)
    qml='''import QtQuick
import QtQuick.Window
import "../../components"
import "../../widgets"
import "../../widgets/publisher"
import "../../widgets/hub"
import "../../widgets/weather"
import "../../services/files"
import "../../widgets/CredenzaMediaBrowsing.js" as MediaBrowse
import "../../widgets/CredenzaSoulSavePolicy.js" as SavePolicy
import "../../widgets/CredenzaFilePickerPolicy.js" as PickerPolicy
Window {
 id:w;width:900;height:700;visible:true;color:"#140d20"
 property var results:[]
 property int cancellations:0
 property int otherCancellations:0
 property bool menuOpen:false
 property string consumer:""
 property var markdownResult:null
 property var editor:null
 property var editorRequest:null
 property var pendingCd:null
 property var pendingTape:null
 property var pendingCassetteReturn:null
 property var pendingDisc:null
 property var pendingDvd:null
 property var pendingCassetteIssue:null
 property var pendingFileOutlet:null
 property var usbRequest:null
 function cancelEditor(){editor=null}
 onMenuOpenChanged:if(menuOpen)ordinaryFiles.refreshBrowse();else cancelSoulImagePick(null,false);
 '''+lease+'''
 FileService{id:ordinaryFiles;objectName:"actualProvider";shelfUnifiedBrowse:true;measureDirectoryWitness:true
   shelfMediaBrowse:MediaBrowse.allowed(currentDir,homeDir,"")}
 Item{id:other}
 CredenzaExplorerLayout {
   id:fileBody;objectName:"actualBrowser";anchors.fill:parent;visible:w.menuOpen;z:10
   storageActive:w.menuOpen
   fileProvider:ordinaryFiles;filesView:true;unifiedBrowser:true;gridMode:false
   soulImagePicker:!!w.soulImagePick
   soulImagePickerPurpose:w.soulImagePick?.purpose??"open"
   soulSaveSpec:w.soulImagePick?.purpose==="save"?w.soulImagePick.spec:null
   generalPickerSpec:w.soulImagePick?.purpose==="general"?w.soulImagePick.spec:null
   onGeneralChosen:rows=>w.finishGeneralPick(rows)
   onSoulImageChosen:row=>w.finishSoulImagePick(row)
   onSoulSaveChosen:name=>w.finishSoulSavePick(name)
   onSoulImageCanceled:w.cancelSoulImagePick()
 }
 PromptAttachmentIngress{
   id:ingress;objectName:"actualIngress"
   onFilesSelected:urls=>w.results=urls
   onSelectionRejected:w.cancellations++
 }
 PublisherMediaPicker{id:publisher;onFileSelected:url=>w.results=[url];onCancelled:w.otherCancellations++}
 NoteImageFileDialog{id:noteImage;onSelected:url=>w.results=[url];onCancelled:w.otherCancellations++}
 AlarmWavImportDialog{id:alarm;onFileSelected:url=>w.results=[url];onCancelled:w.otherCancellations++}
 NoteMarkdownFileDialog{id:markdown;onCompleted:result=>w.markdownResult=result}
 FinanceBankingPane{id:finance;objectName:"actualFinance";anchors.fill:parent;visible:w.consumer==="finance";active:visible;selectedTool:"import"}
 StationMagickTarotPane{id:tarot;objectName:"actualTarot";anchors.fill:parent;visible:w.consumer==="tarot"}
 Component.onCompleted:CredenzaFilePicker.endpoint=w
 function openPublisher(){return publisher.openChooser()}
 function openNoteImage(){return noteImage.begin()}
 function openAlarm(){return alarm.openChooser()}
 function beginMarkdown(){markdown.begin("import","",65536)}
 function showConsumer(value){consumer=value}
 function backHome(){return fileBody.goExternal(ordinaryFiles.homeDir)}
 function begin(){return ingress.openPicker()}
 function cancel(){ingress.closePicker()}
 function otherPick(mode,ext){return CredenzaFilePicker.request(other,{mode:mode,title:"OTHER FIXTURE",extensions:Array.from(ext)},
     urls=>w.results=urls,()=>w.otherCancellations++)}
 function alienCancel(){return CredenzaFilePicker.cancel(other)}
 function soulPick(){return beginSoulImagePick(other,row=>w.results=[row.path],()=>w.otherCancellations++,"open")}
 function clear(){results=[]}
}
'''
    component.setData(qml.encode(),QUrl.fromLocalFile(str(repo/"tests/fixtures/CredenzaCommonPickerFixture.qml")))
    assert component.isReady(),component.errorString()
    w=component.create();assert w;QTest.qWait(100)
    provider=w.findChild(QObject,"actualProvider");browser=w.findChild(QObject,"actualBrowser")
    ingress=w.findChild(QObject,"actualIngress");scan=provider.findChild(QObject,"fileServiceBrowseProcess")
    def visual(item,name):
        if item.objectName()==name and item.isVisible():return item
        for child in item.childItems():
            match=visual(child,name)
            if match:return match
    def find(name):
        result=visual(w.contentItem(),name);assert result is not None,name;return result
    def click(name,mod=Qt.NoModifier):
        item=find(name);point=item.mapToScene(QPointF(item.width()/2,item.height()/2)).toPoint()
        assert 0<=point.x()<w.width() and 0<=point.y()<w.height(),(name,point)
        QTest.mouseClick(w,Qt.LeftButton,mod,point);QTest.qWait(100)
    def listing():
        QTest.qWait(70)
        assert scan.property("running")
        r=subprocess.run(scan.property("command").toVariant(),env=dict(os.environ,HOME=str(home)),capture_output=True,check=True)
        scan.stdoutClosed(r.stdout.decode());scan.stderrClosed(r.stderr.decode());scan.finish(r.returncode);QTest.qWait(180)
    def row(name,mods=Qt.NoModifier):
        i=next(i for i,r in enumerate(browser.property("rows").toVariant()) if r["name"]==name)
        click("shelfFile_"+str(i),mods)
    def results():return w.property("results").toVariant()
    assert w.begin() and ingress.property("pickerVisible") and w.property("menuOpen")
    assert not w.otherPick("file",["txt"]) and not w.alienCancel()
    listing()
    row("alpha #.txt");row("gamma.txt",Qt.ControlModifier)
    assert find("credenzaPickerSelectionCount").property("text").startswith("2 SELECTED")
    if os.environ.get("PA_CREDENZA_PICKER_PREVIEW"):w.grabWindow().save(os.environ["PA_CREDENZA_PICKER_PREVIEW"])
    click("shelfOpenFile")
    assert results()==[(home/"alpha #.txt").as_uri(),(home/"gamma.txt").as_uri()]
    assert not ingress.property("pickerVisible") and not w.property("menuOpen")
    w.clear();assert w.begin();listing();row("beta.png")
    click("shelfSoulImageCancel");assert not results() and w.property("cancellations")==1
    assert not ingress.property("pickerVisible")
    assert w.otherPick("file",["txt"]);listing()
    assert "beta.png" not in [r["name"] for r in browser.property("rows").toVariant()]
    assert "linked.txt" not in [r["name"] for r in browser.property("rows").toVariant()]
    row("gamma.txt");click("shelfOpenFile");assert results()==[(home/"gamma.txt").as_uri()]
    w.clear();assert w.begin();listing();row("gamma.txt")
    (home/"gamma.txt").unlink();click("shelfRefresh");listing()
    assert not find("shelfOpenFile").property("available") and not results()
    click("shelfSoulImageCancel");assert w.property("cancellations")==2
    w.clear();assert w.otherPick("directory",[]);listing()
    row("Documents");click("shelfOpenFolder");listing();click("shelfOpenFile")
    assert results()==[(home/"Documents").as_uri()]
    w.clear();assert w.soulPick();listing();click("shelfSoulImageCancel")
    assert w.property("otherCancellations")==1 and not results()
    # Real mounted single-file adapters use the same sole lease and exact URL.
    assert w.backHome();listing()
    for open_fn,name in ((w.openPublisher,"beta.png"),(w.openNoteImage,"beta.png"),(w.openAlarm,"song.mp3")):
        w.clear();assert open_fn();listing();row(name);click("shelfOpenFile")
        assert results()==[(home/name).as_uri()]
    w.clear();w.showConsumer("finance");QTest.qWait(130);click("financeChooseStatement");listing()
    assert [r["name"] for r in browser.property("rows").toVariant() if not r["isDir"]]==["statement.csv"]
    row("statement.csv");click("shelfOpenFile")
    finance=w.findChild(QObject,"actualFinance");worker=finance.findChild(QObject,"financeStatementFileReader")
    assert worker.property("running") and finance.property("fileState")=="pending"
    QTest.qWait(80);frame=worker.property("inputText")
    assert json.loads(frame)["fileUrl"]==(home/"statement.csv").as_uri()
    out=subprocess.run(worker.property("command").toVariant(),input=frame,text=True,capture_output=True)
    worker.stdoutClosed(out.stdout);worker.finish(out.returncode);QTest.qWait(100)
    assert finance.property("fileState")=="ready"
    # Source/view change retires the still-open selection before any file read.
    click("financeChooseStatement");listing();row("statement.csv");w.showConsumer("");QTest.qWait(120)
    assert not w.property("menuOpen") and not worker.property("running")
    w.showConsumer("tarot");QTest.qWait(130);click("tarotArtworkFolderBrowse");listing()
    row("Documents");click("shelfOpenFolder");listing();click("shelfOpenFile")
    assert w.findChild(QObject,"actualTarot").property("localArtworkDirectory")==str(home/"Documents")
    w.showConsumer("");QTest.qWait(100);assert w.backHome();listing()
    w.beginMarkdown();listing();row("note.md");click("shelfOpenFile")
    worker=w.findChild(QObject,"noteMarkdownTransferWorker");assert worker.property("running")
    QTest.qWait(80);frame=worker.property("inputText")
    assert json.loads(frame)["url"]==(home/"note.md").as_uri()
    out=subprocess.run(worker.property("command").toVariant(),input=frame,text=True,capture_output=True)
    worker.stdoutClosed(out.stdout);worker.finish(out.returncode);QTest.qWait(100)
    result=w.property("markdownResult").toVariant()
    assert result["ok"] and result["body"]=="# Private fixture note"
    w.close()
print("CREDENZA_COMMON_PICKER_NATIVE_PASS actual ingress/lease/visual rows, real filesystem scanner, multi/filter/folder, exact URL, busy/nonowner refusal and cancel; Publisher/Notes/Alarm exact adapters, actual Finance CSV + Tarot folder, real Markdown import reader")
