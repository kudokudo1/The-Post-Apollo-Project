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
    (home/"My Pictures").mkdir()
    (home/"My Pictures"/"photo-alpha.png").write_bytes(b"synthetic")
    (home/"My Pictures"/"note-beta.txt").write_text("fixture")
    (home/".config").mkdir()
    (home/".config"/"user-dirs.dirs").write_text('XDG_PICTURES_DIR="$HOME/My Pictures"\n')
    import shutil
    profile=Path("/usr/share/color/icc/ghostscript/default_cmyk.icc")
    assert profile.is_file()
    shutil.copy2(profile,home/"print #.icc")
    (home/"alpha #.txt").write_text("fixture")
    (home/"beta.png").write_bytes(b"fixture")
    (home/"gamma.txt").write_text("fixture")
    (home/"song.mp3").write_bytes(b"synthetic selection only")
    (home/"note.md").write_text("# Private fixture note")
    (home/"synthetic-ca.pem").write_bytes(b"synthetic selection metadata only")
    (home/"synthetic.pac").write_text('function FindProxyForURL(url,host){return "DIRECT";}\n')
    (home/"synthetic.json").write_text('{"runner":{"name":"activebackup"},"fixture":true}')
    (home/"duplicate.json").write_text('{"x":1,"x":2}')
    (home/"revocations").mkdir()
    (home/"statement.csv").write_text("Date,Description,Amount\n2026-01-01,Fixture,-12.34\n")
    (home/"linked.txt").symlink_to(home/"gamma.txt")
    (home/"Documents"/"inside.txt").write_text("fixture")
    qs=temp/"Quickshell";io=qs/"Io";io.mkdir(parents=True)
    (qs/"qmldir").write_text("module Quickshell\nScope 1.0 Scope.qml\nsingleton Quickshell 1.0 Quickshell.qml\n")
    (qs/"Scope.qml").write_text("import QtQuick\nItem {width:0;height:0}")
    (qs/"Quickshell.qml").write_text('pragma Singleton\nimport QtQuick\nQtObject { function env(key) { return key==="HOME"?'+json.dumps(str(home))+':"" } function shellPath(path) { return '+json.dumps(str(repo)+'/')+'+path } function execDetached(command) { throw Error("unexpected launch") } }')
    (io/"qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nStdioCollector 1.0 StdioCollector.qml\nSplitParser 1.0 SplitParser.qml\n")
    (io/"StdioCollector.qml").write_text('import QtQuick\nQtObject {property string text:"";signal streamFinished()}')
    (io/"SplitParser.qml").write_text("import QtQuick\nQtObject {property string splitMarker;signal read(string line)}")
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
 onRunningChanged:if(running){inputText="";if(stdout&&"text" in stdout)stdout.text="";if(stderr&&"text" in stderr)stderr.text="";Qt.callLater(started)}
 function exec(argv){if(running)throw Error("overlap");command=Array.isArray(argv)?argv:argv.command;inputText="";running=true}
 function write(value){inputText+=value}
 function stdoutClosed(value){stdout.text=value;stdout.streamFinished()}
 function stderrClosed(value){stderr.text=value;stderr.streamFinished()}
 function finish(code){running=false;exited(code,0)}
}''')
    place=temp/"qs/services/location";place.mkdir(parents=True)
    (place/"qmldir").write_text("module qs.services.location\nsingleton PlaceRegistry 1.0 PlaceRegistry.qml\n")
    (place/"PlaceRegistry.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject{readonly property string storageState:'unavailable';readonly property var effectivePlace:null}")
    from PIL import Image
    Image.new("RGB",(32,24),"#c75a31").save(home/"synthetic.png")
    (home/"invalid.png").write_bytes(b"not an image")
    (home/"shape.svg").write_text('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 30 15"><path fill="#FF8800" d="M1 1 H14 V14 H1 Z"/></svg>')
    from fontTools.fontBuilder import FontBuilder
    from fontTools.pens.ttGlyphPen import TTGlyphPen
    builder=FontBuilder(1000,isTTF=True)
    builder.setupGlyphOrder([".notdef","block"])
    builder.setupCharacterMap({65:"block"})
    pen=TTGlyphPen(None);pen.moveTo((100,0));pen.lineTo((700,0));pen.lineTo((700,730));pen.lineTo((100,730));pen.closePath()
    builder.setupGlyf({".notdef":TTGlyphPen(None).glyph(),"block":pen.glyph()})
    builder.setupHorizontalMetrics({g:(800,0) for g in [".notdef","block"]})
    builder.setupHorizontalHeader(ascent=900,descent=-200)
    builder.setupNameTable({"familyName":"Synthetic Picker Font","styleName":"Regular","uniqueFontIdentifier":"Synthetic Picker Font","fullName":"Synthetic Picker Font","psName":"SyntheticPickerFont"})
    builder.setupOS2(sTypoAscender=900,sTypoDescender=-200,usWinAscent=900,usWinDescent=200)
    builder.setupPost();builder.save(home/"synthetic.ttf")
    subprocess.run(["/usr/bin/ffmpeg","-nostdin","-v","error","-f","lavfi","-i","color=c=red:s=32x32:d=0.2","-c:v","mpeg4",str(home/"clip.mp4")],check=True)
    subprocess.run(["/usr/bin/ffmpeg","-nostdin","-v","error","-f","lavfi","-i","sine=frequency=440:duration=0.2","-c:a","aac",str(home/"synthetic.m4a")],check=True)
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
 property var markdownSaved:null
 property string specializedMode:""
 property var specializedResult:null
 property string pickedMusicFolder:""
 property var proxyDraft:({})
 property var teamDraft:({})
 property var profileReceipt:({id:"fixture",path:"/fixture/profile",version:"1",owner:":1.2",type:"ethernet",
   securityDetails:{enterprise:{enabled:true,editable:true,availableMethods:["tls"],method:"tls",identity:"fictional",systemCaCerts:false}},
   proxy:{editable:true,method:1,pacUrlEditable:true,pacScriptEditable:true,pacScriptConfigured:false},
   link:{editableFields:["rawConfig"],structuredEditable:true},members:[]})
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
 Connections{target:ordinaryFiles;function onScanLoadingChanged(){if(!ordinaryFiles.scanLoading&&w.generalInitialPending)Qt.callLater(w.acceptGeneralInitialDirectory)}}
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
 NoteMarkdownFileDialog{id:markdownOut;objectName:"actualMarkdownOut";onCompleted:result=>w.markdownSaved=result}
 function saveMarkdown(){markdownOut.begin("export","# New synthetic note",65536)}
 function savePrint(){return printArchive.exportPrint(false)}
 function prepareVideo(){const v=printArchive.timelapseVideo;v.stopReason="";v.request={header:{name:"Synthetic",count:2,width:32,height:24,fps:6}};v.choosing=true;}
 function videoEvent(value){printArchive.timelapseVideo.handle(value)}
 function closeVideo(){return printArchive.timelapseVideo.cancelForWindowClose()}

 FinanceBankingPane{id:finance;objectName:"actualFinance";anchors.fill:parent;visible:w.consumer==="finance";active:visible;selectedTool:"import"}
 StationMagickTarotPane{id:tarot;objectName:"actualTarot";anchors.fill:parent;visible:w.consumer==="tarot"}
 Component{id:pictureReader;CreationStationPictureReader{}}
 Component{id:textureReader;CreationStationTextureReader{}}
 Component{id:iconReader;CreationStationIconReader{}}
 Component{id:fontReader;CreationStationFontReader{}}
 Component{id:svgReader;CreationStationSvgReader{}}
 Loader{id:specialReader;objectName:"specialReader";active:w.specializedMode!=="";sourceComponent:({picture:pictureReader,texture:textureReader,icon:iconReader,font:fontReader,svg:svgReader})[w.specializedMode]
   onLoaded:if(w.specializedMode==="svg")item.start()
 }
 Connections{target:specialReader.item;function onCompleted(code,payload){w.specializedResult={code:code,payload:payload};Qt.callLater(()=>w.specializedMode="")}}
 QtObject{id:hifiOwner;property bool running:false;property bool preferenceReady:false;property string savedFolder:ordinaryFiles.homeDir+"/Documents";property var preference:({enabled:false,shared:false});property string failure:"";property var suggestedOutput:null}
 MediaDeckHifiSetup{id:hifiSetup;objectName:"actualHifiSetup";visible:false;active:true;owner:hifiOwner;material:Colors.forestPlastic("post-apollo-black")
   onFolderSelected:path=>w.pickedMusicFolder=path}
 MediaDeckVideoScreen{id:hifiVideo;objectName:"actualHifiVideo";visible:false;deckOpen:w.consumer==="video";width:320;height:250}
 QtObject{id:networkOwner;property bool busy:false;property bool outcomeUnknown:false
   signal settled(bool ok,var result,string action)
   function readTeamConfig(p){return false}function readProxy(p){return false}}
 NetworkEnterpriseSettings{id:enterprise;objectName:"actualEnterprise";width:620;visible:w.consumer==="enterprise";profile:w.profileReceipt;owner:networkOwner}
 NetworkProxySettings{id:proxy;objectName:"actualProxy";width:620;visible:w.consumer==="pac";profile:w.profileReceipt;owner:networkOwner;draft:w.proxyDraft;onEdited:d=>w.proxyDraft=d}
 NetworkTeamSettings{id:team;objectName:"actualTeam";width:620;visible:w.consumer==="team";profile:w.profileReceipt;owner:networkOwner;draft:w.teamDraft;admitted:true;advanced:true;tab:"raw";onChanged:d=>w.teamDraft=Object.assign({},w.teamDraft,d)}
 NetworkNativeVpnPane{id:vpn;objectName:"actualVpn";width:620;height:650;visible:w.consumer==="vpn";activeForm:visible;receipt:w.profileReceipt;mode:"vpn-openvpn";fields:[{key:"crl-verify-dir",label:"Live directory",kind:"directory",group:"SECURITY",default:"",options:[]}]}
 SoulArtboardDraft{id:printDoc;objectName:"printDoc"}
 SoulCanvasArchiveReader{id:printArchive;doc:printDoc;objectName:"printArchive"}
 function choosePrint(){return printArchive.createPrint(24,16,{dpi:300,colorExpression:"CMYK",unit:"px",project:1,paperColor:null},"Print fixture",Qt.point(0,0),false,false)}
 Component.onCompleted:CredenzaFilePicker.endpoint=w
 function bringRow(index){function find(i){if(i.objectName==="shelfOrdinaryEntries")return i;for(const c of i.children??[]){const hit=find(c);if(hit)return hit;}return null;}find(fileBody)?.positionViewAtIndex(index,GridView.Contain)}
 function pickPac(){consumer="pac";return proxy.requestImport()}
 function pickTeam(){consumer="team";return team.requestImport()}
 function pickVpn(){consumer="vpn";return vpn.chooseFile(vpn.fields[0])}
 function specialize(kind){specializedResult=null;specializedMode=kind}
 function chooseMusic(){return hifiSetup.chooseFolder()}
 function chooseVideo(){consumer="video";return hifiVideo.choose()}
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
        places=provider.findChild(QObject,"credenzaPlacesProcess")
        if places.property("running"):
            rp=subprocess.run(places.property("command").toVariant(),env=dict(os.environ,HOME=str(home),XDG_CONFIG_HOME=str(home/".config")),capture_output=True,check=True)
            places.stdoutClosed(rp.stdout.decode());places.finish(0);QTest.qWait(80)
        assert scan.property("running")
        r=subprocess.run(scan.property("command").toVariant(),env=dict(os.environ,HOME=str(home)),capture_output=True,check=True)
        scan.stdoutClosed(r.stdout.decode());scan.stderrClosed(r.stderr.decode());scan.finish(r.returncode);QTest.qWait(180)
    def row(name,mods=Qt.NoModifier):
        i=next(i for i,r in enumerate(browser.property("rows").toVariant()) if r["name"]==name)
        w.bringRow(i);QTest.qWait(60);click("shelfFile_"+str(i),mods)
    def results():return w.property("results").toVariant()
    assert w.otherPick("files",[]);listing()
    assert provider.property("picturesPlace")==str(home/"My Pictures")
    click("shelfPlace_Pictures");listing();assert provider.property("currentDir")==str(home/"My Pictures")
    assert not provider.property("scanShelfMedia") and not provider.property("browseDirectoryIdentity").toVariant()
    click("shelfFilesFilter")
    for key in (Qt.Key_P,Qt.Key_H,Qt.Key_O,Qt.Key_T,Qt.Key_O):QTest.keyClick(w,key)
    QTest.qWait(100)
    assert browser.property("fileFilter").lower()=="photo"
    assert [r["name"] for r in browser.property("rows").toVariant() if not r.get("isParent")]==["photo-alpha.png"]
    QTest.keyClick(w,Qt.Key_Return);QTest.qWait(80)
    click("credenzaSearchClear");assert browser.property("fileFilter")==""
    click("shelfPlace_Home");listing();assert browser.property("fileFilter")==""
    w.setWidth(520);QTest.qWait(180);click("shelfPane_places");click("shelfPlace_Pictures");listing()
    assert provider.property("currentDir")==str(home/"My Pictures")
    click("shelfPane_places");click("shelfPlace_Home");listing();w.setWidth(900);QTest.qWait(100)
    click("shelfSoulImageCancel")
    w.setProperty("otherCancellations",0)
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
    def run_worker(worker):
        assert worker.property("running")
        cmd=worker.property("command").toVariant()
        assert "--inspect-uri" in cmd
        out=subprocess.run(cmd,text=True,capture_output=True)
        worker.stdoutClosed(out.stdout)
        if worker.property("stderr"):worker.stderrClosed(out.stderr)
        worker.finish(out.returncode);QTest.qWait(160)
        return out
    for kind,name in (("picture","synthetic.png"),("texture","synthetic.png"),("icon","synthetic.png"),("font","synthetic.ttf"),("svg","shape.svg"),("picture","invalid.png")):
        w.specialize(kind);QTest.qWait(130);listing();row(name);click("shelfOpenFile")
        worker=w.findChild(QObject,"credenzaValidatedReaderProcess");assert worker
        out=run_worker(worker)
        result=w.property("specializedResult").toVariant()
        assert result["code"]==(65 if name=="invalid.png" else 0),(kind,result["code"],out.stderr)
        if result["code"]==0:
            value=json.loads(result["payload"])
            assert str(home) not in result["payload"] and isinstance(value,dict)
    w.specialize("font");QTest.qWait(130);listing();click("shelfSoulImageCancel")
    assert w.property("specializedResult").toVariant()["code"]==1
    assert w.chooseMusic();listing()
    # Native start-directory navigation may initiate the second real scan.
    QTest.qWait(150)
    if scan.property("running"):listing()
    assert browser.property("currentPath")==str(home/"Documents")
    click("shelfOpenFile");worker=w.findChild(QObject,"hifiFolderSelectionWorker")
    out=run_worker(worker);assert out.returncode==0 and w.property("pickedMusicFolder")==str(home/"Documents")
    assert w.backHome();listing();assert w.chooseVideo();listing();row("clip.mp4");click("shelfOpenFile")
    worker=w.findChild(QObject,"hifiVideoSelectionWorker");out=run_worker(worker)
    assert out.returncode==0 and w.findChild(QObject,"actualHifiVideo").property("media").toVariant()["path"]==str(home/"clip.mp4")
    w.showConsumer("");QTest.qWait(100)
    # Actual existing PX-7 helper verifies selected audio without playback.
    out=subprocess.run(["/usr/bin/python3","-B",str(repo/"scripts/media/hifi_minidisc_source.py"),"--inspect-uri",(home/"synthetic.m4a").as_uri()],capture_output=True,text=True)
    assert out.returncode==0 and json.loads(out.stdout)["kind"]=="dataplay-aac"
    # Protected Network selection passes only a bounded URI through stdin;
    # the original profile/draft owner and exact validator still decide.
    def network_worker(name,selected):
        worker=w.findChild(QObject,name);assert worker.property("running")
        QTest.qWait(70);args=worker.property("command").toVariant();frame=worker.property("inputText")
        assert "--inspect-stdin" in args and str(home) not in repr(args)
        assert json.loads(frame)=={"uri":selected.as_uri()}
        out=subprocess.run(args,input=frame,text=True,capture_output=True)
        worker.stdoutClosed(out.stdout);worker.finish(out.returncode);QTest.qWait(100)
        return out
    w.showConsumer("enterprise");QTest.qWait(130)
    click("networkEnterpriseCaChoose");listing();row("synthetic-ca.pem");click("shelfOpenFile")
    out=network_worker("networkEnterpriseSelectionWorker",home/"synthetic-ca.pem")
    assert out.returncode==0 and find("networkEnterpriseCaInput").property("text")==str(home/"synthetic-ca.pem")
    assert w.pickPac();listing();row("synthetic.pac");click("shelfOpenFile")
    out=network_worker("networkPacSelectionWorker",home/"synthetic.pac");assert out.returncode==0
    assert w.property("proxyDraft").toVariant()["pacScript"]==(home/"synthetic.pac").read_text()
    assert w.pickTeam();listing();row("synthetic.json");click("shelfOpenFile")
    out=network_worker("networkTeamSelectionWorker",home/"synthetic.json");assert out.returncode==0
    prior=w.property("teamDraft").toVariant()
    assert prior["rawConfig"]==(home/"synthetic.json").read_text()
    assert w.pickTeam();listing();row("duplicate.json");click("shelfOpenFile")
    out=network_worker("networkTeamSelectionWorker",home/"duplicate.json")
    assert out.returncode==65 and w.property("teamDraft").toVariant()==prior
    assert w.pickVpn();listing();row("revocations");click("shelfOpenFolder");listing();click("shelfOpenFile")
    out=network_worker("networkVpnSelectionWorker",home/"revocations");assert out.returncode==0
    assert w.findChild(QObject,"actualVpn").property("values").toVariant()["crl-verify-dir"]==str(home/"revocations")
    w.showConsumer("");QTest.qWait(100)
    assert w.backHome();listing();assert w.pickPac();listing();w.showConsumer("");QTest.qWait(100)
    assert not w.property("menuOpen") and not w.findChild(QObject,"networkPacSelectionWorker").property("running")
    assert w.choosePrint();listing();row("print #.icc");click("shelfOpenFile")
    arch=w.findChild(QObject,"soulArchiveSelectionWorker");assert arch.property("running")
    QTest.qWait(80);frame=arch.property("inputText");assert json.loads(frame)["profileUri"]==(home/"print #.icc").as_uri()
    env=dict(os.environ,XDG_DATA_HOME=str(temp/"printdata"));out=subprocess.run(arch.property("command").toVariant(),input=frame,text=True,capture_output=True,env=env)
    assert out.returncode==0,out.stderr;arch.stdoutClosed(out.stdout);arch.finish(0);QTest.qWait(100)
    assert len(w.findChild(QObject,"printDoc").property("openBoardIds").toVariant())==2,(w.findChild(QObject,"printDoc").property("openBoardIds").toVariant(),w.findChild(QObject,"printArchive").property("notice"),w.findChild(QObject,"printDoc").property("notice"),out.stdout[:300])
    assert w.choosePrint();listing();click("shelfSoulImageCancel");QTest.qWait(100)
    assert not arch.property("running") and not w.findChild(QObject,"printArchive").property("busy")
    w.saveMarkdown();listing();assert find("shelfSoulSaveName").property("text")=="Note.md"
    click("shelfSoulSaveNew");mw=w.findChild(QObject,"actualMarkdownOut").findChild(QObject,"noteMarkdownTransferWorker")
    QTest.qWait(100);frame=mw.property("inputText");data=json.loads(frame);assert data["destination"]["name"]=="Note.md"
    out=subprocess.run(mw.property("command").toVariant(),input=frame,text=True,capture_output=True);assert out.returncode==0,out.stdout
    mw.stdoutClosed(out.stdout);mw.finish(0);QTest.qWait(80);assert (home/"Note.md").read_text()=="# New synthetic note"
    assert w.savePrint();listing();assert find("shelfSoulSaveName").property("text")=="Print fixture.tiff";click("shelfSoulSaveNew")
    QTest.qWait(80);frame=arch.property("inputText");data=json.loads(frame);assert data["destination"]["name"]=="Print fixture.tiff"
    out=subprocess.run(arch.property("command").toVariant(),input=frame,text=True,capture_output=True,env=env);assert out.returncode==0,out.stdout
    arch.stdoutClosed(out.stdout);arch.finish(0);QTest.qWait(80)
    from PIL import Image
    with Image.open(home/"Print fixture.tiff") as im:assert im.mode=="CMYK" and im.size==(24,16)
    w.prepareVideo();vw=w.findChild(QObject,"soulTimelapseSelectionWorker");vw.setProperty("running",True);QTest.qWait(80)
    w.videoEvent('{"event":"destination-ready"}');listing();assert find("shelfSoulSaveName").property("text")=="Synthetic-timelapse.mp4";click("shelfSoulSaveNew");QTest.qWait(80)
    # The real encoder receives all its actual RGBA frame packets. Only QML
    # frame capture events were synthesized here; final admission is the real
    # production owner and native picker, not the fixture-output bypass.
    import base64
    packets=[json.loads(vw.property("inputText").splitlines()[0]),*({"index":i,"rgba":base64.b64encode(bytes([255,64,0,255])*32*24).decode()} for i in range(2)),{"end":True},json.loads(vw.property("inputText").splitlines()[-1])]
    assert packets[-1]["destination"]["name"]=="Synthetic-timelapse.mp4"
    assert not w.closeVideo() and vw.property("running")
    stream="".join(json.dumps(packet)+"\n" for packet in packets)
    args=vw.property("command").toVariant();assert "--selected-destination" in args
    out=subprocess.run(args,input=stream,text=True,capture_output=True,env=env);assert out.returncode==0,out.stdout
    for line in out.stdout.splitlines():
        if json.loads(line)["event"]=="result":w.videoEvent(line)
    vw.finish(0);QTest.qWait(80)
    video=home/"Synthetic-timelapse.mp4";assert video.is_file();prior=video.read_bytes()
    rejected=subprocess.run(args,input=stream,text=True,capture_output=True,env=env);assert rejected.returncode!=0 and video.read_bytes()==prior
    w.close()
print("CREDENZA_COMMON_PICKER_NATIVE_PASS actual ingress/lease/visual rows, real filesystem scanner, multi/filter/folder, exact URL, busy/nonowner refusal and cancel; Publisher/Notes/Alarm exact adapters, actual Finance CSV + Tarot folder, real Markdown import reader; specialized Creation PNG/font/SVG typed readers and Hi-Fi music-folder/MP4/audio proof; actual Network CA/PAC/Team/CRL selection through stdin, stale/cancel refusal; actual Soul CMYK profile selection and archive creation, actual no-overwrite Markdown, TIFF, MP4 export")
