#!/usr/bin/env python3
"""Actual Credenza view/pointer and native QSettings cold roundtrip.
Only Quickshell's process transport is stubbed; no process launched here.
"""
import os,json,tempfile,subprocess,sys
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
if len(sys.argv)==1:
    with tempfile.TemporaryDirectory() as config:
        env=dict(os.environ,XDG_CONFIG_HOME=config)
        for phase in ("write","read"):
            subprocess.run([sys.executable,__file__,phase],env=env,check=True)
    raise SystemExit(0)
from PySide6.QtCore import QUrl,QPointF,QRectF,QObject,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlComponent,QQmlEngine
from PySide6.QtQuick import QQuickWindow,QQuickItem
from PySide6.QtTest import QTest
repo=Path(__file__).resolve().parents[2]
app=QGuiApplication([]);app.setOrganizationName("PostApolloTest");app.setApplicationName("CredenzaGallery")
with tempfile.TemporaryDirectory() as scratch:
    temp=Path(scratch);home=temp/"home";home.mkdir()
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
import "../../widgets/CredenzaFileSizes.js" as Sizes
Window {
    id:window; width:520;height:550;visible:true;color:"#08040f"
    CredenzaBrowsePreferences{id:prefs;objectName:"actualPrefs"}
    property alias directory:provider.currentDir
    property alias opened:provider.opened
    property alias refreshed:provider.refreshed
    property string editKind:""
    property string editPath:""
    function measuredKey(){return Sizes.key(explorer.rows[1])}
    function currentFolderSize(){return explorer.fileRowSize(explorer.rows[1])}
    function seedFolderReceipt(){
        const meter=explorer.children.find(item=>item.objectName==="credenzaFolderMeter")
        const next={};next[measuredKey()]={state:"ready",bytes:4096,files:1,folders:0}
        meter.results=next
    }
    QtObject {
        id:provider
        property string currentDir:"/fixture"
        property string homeDir:"/fixture"
        property string browseRowsDirectory:currentDir
        property bool scanLoading:false
        property string scanError:""
        property var measuredDirectoryIdentity:[]
        property int opened:0
        property int refreshed:0
        property var homeEntries:[
            {name:"Alpha.mp3",path:"/fixture/Alpha.mp3",kind:"f",mime:"audio/mpeg",isDir:false,_fileRecord:true,permissions:"-rw-------",sizeBytes:1234567},
            {name:"Album",path:"/fixture/Album",kind:"d",mime:"inode/directory",isDir:true,_fileRecord:true,permissions:"drwx------",identity:["1","2"],changeExact:"5.0"},
            {name:"Report.txt",path:"/fixture/Report.txt",kind:"f",mime:"text/plain",isDir:false,_fileRecord:true,permissions:"-rw-------",sizeBytes:5}
        ]
        property var entries:currentDir==="/fixture"?homeEntries:currentDir==="/fixture/Album"?[{name:"Inner.txt",path:"/fixture/Album/Inner.txt",kind:"f",mime:"text/plain",isDir:false,_fileRecord:true,permissions:"-rw-------",sizeBytes:4}]:[]
        function parentPath(p){return p==="/fixture/Album"?"/fixture":"/"}
        function humanBytes(n){return n+" B"}
        function modifiedText(r){return ""}
        function enterDirectory(r){if(!r.isDir||!["/fixture","/fixture/Album"].includes(r.path))return false;currentDir=r.path;return true}
        function openEntry(r){if(!entries.includes(r)||r.kind!=="f")return false;opened++;return true}
        function refreshBrowse(){refreshed++}
    }
    CredenzaExplorerLayout {
        id:explorer;objectName:"actualCredenzaGallery";anchors.fill:parent
        filesView:true;unifiedBrowser:true;fileProvider:provider;gridMode:[1,2].includes(prefs.activeUnifiedMode)
        galleryMode:prefs.activeUnifiedMode===2
        onViewModeSelected:mode=>prefs.choose("unified",mode)
        onEditRequested:(action,entry)=>{window.editKind=action;window.editPath=entry?.path??"";editAction=action;editOriginal=entry?.name??"";editReady=true}
        onEditCanceled:{editAction="";editReady=false}
    }
}'''
    component.setData(qml.encode(),QUrl.fromLocalFile(str(repo/"tests/fixtures/CredenzaGalleryFixture.qml")))
    assert component.isReady(),component.errorString()
    w=component.create();assert w;QTest.qWait(240)
    layout=w.findChild(QObject,"actualCredenzaGallery");prefs=w.findChild(QObject,"actualPrefs")
    def visual(item,name,only_visible=True):
        if item.objectName()==name and (item.isVisible() or not only_visible):return item
        for child in item.childItems():
            hit=visual(child,name,only_visible)
            if hit:return hit
    def get(name,visible=True):return visual(w.contentItem(),name,visible)
    def click(name):
        i=get(name);assert i,name
        p=i.mapToScene(QPointF(i.width()/2,i.height()/2)).toPoint();QTest.mouseClick(w,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(160)
    if sys.argv[1]=="read":
        assert prefs.property("unifiedMode")==2 and prefs.property("fileMode")==0 and prefs.property("mediaMode")==1
        assert layout.property("viewMode")==2
        assert get("shelfEntryCarrier_0").property("galleryPrintReady")
        print("CREDENZA_GALLERY_COLD_PASS")
    else:
        assert prefs.property("unifiedMode")==-1 and prefs.property("fileMode")==0 and prefs.property("mediaMode")==1
        assert layout.property("viewMode")==0
        assert prefs.choose("files",1);QTest.qWait(100)
        assert prefs.property("activeUnifiedMode")==1 and layout.property("viewMode")==1
        assert prefs.choose("files",0);QTest.qWait(100)
        assert layout.property("viewMode")==0
        click("shelfFile_0")
        assert layout.property("selectedPath")=="/fixture/Alpha.mp3"
        click("shelfViewGrid")
        assert layout.property("viewMode")==1 and get("shelfEntryExternalName_0")
        click("shelfViewGallery")
        assert layout.property("viewMode")==2 and prefs.property("unifiedMode")==2
        assert layout.property("selectedPath")=="/fixture/Alpha.mp3"
        carrier=get("shelfEntryCarrier_0");assert carrier.property("galleryPrintReady")
        assert not get("shelfEntryExternalName_0")
        assert get("mediaGalleryFilenameInk").property("text")=="Alpha.mp3"
        assert get("discNameRule_0").property("text")=="Alpha.mp3"
        assert not get("discNameRule_1") and not get("discNameRule_2")
        def assert_full_disc():
            art=get("shelfEntryCarrier_0")
            lip=get("mediaFormatDiscUndersideLip").property("item")
            assert lip
            footprint=QRectF(0,0,art.width(),art.height())
            # Include the true source shadow and its stroke, not just the
            # square raster Item. The entire relief fits its actual tile.
            bottom=lip.height()/2+lip.property("radius")+lip.property("depth")+lip.property("rimStrokeWidth")/2
            rect=lip.mapToItem(get("shelfFile_0"),QRectF(0,0,lip.width(),bottom))
            assert rect.bottom()<get("shelfFile_0").height()-1,(rect,get("shelfFile_0").height())
            assert rect.top()>=1 and rect.left()>=1 and rect.right()<=get("shelfFile_0").width()-1
        assert_full_disc()
        assert get("mediaGalleryMetadataInk").property("text")=="MP3 / 1.2 MB"
        assert not any(get("shelfEntryExternalName_"+str(i)) for i in range(3))
        assert not get("shelfGridFolderTotal_1")
        physical=get("shelfGalleryPhysicalCassette")
        assert physical and physical.property("frontOn") and physical.property("physicalCassette") is None
        assert not physical.property("rotating")
        assert get("mediaCassetteTitleInk").property("text")=="Album"
        assert get("mediaCassetteFrontShell").property("source").toString().endswith("folder-apollo-cassette-front.svg")
        assert get("mediaCassetteParentInk").property("text")=="fixture"
        assert get("mediaCassetteSizeInk").property("text") in ("SIZE NOT MEASURED","SIZE UNAVAILABLE")
        assert get("mediaCassetteMoldedDepth").property("source").toString().endswith("mp3-cassette-molded-depth.svg")
        assert get("mediaCassetteMoldedDepth").isVisible()
        assert not get("cassetteGalleryFilenameInk")
        def assert_full_cassette():
            face=get("shelfGalleryPhysicalCassette")
            assert face and face.property("frontOn")
            scale=face.property("paintScale")
            art=face.property("frontPaintBounds")
            assert scale>0
            ink=QRectF(art.x()*scale,art.y()*scale,art.width()*scale,art.height()*scale)
            envelope=face.parentItem()
            mapped=face.mapToItem(envelope,ink)
            assert mapped.left()>=1.99 and mapped.top()>=1.99
            assert mapped.right()<=envelope.width()-1.99 and mapped.bottom()<=envelope.height()-1.99
            assert abs(mapped.width()/mapped.height()-art.width()/art.height())<.001
            tile=get("shelfFile_1")
            actual=face.mapToItem(tile,ink)
            assert actual.left()>=3 and actual.right()<=tile.width()-3
            assert actual.top()>=3 and actual.bottom()<=tile.height()-3
            for index in (0,2):
                sibling=get("shelfFile_"+str(index))
                assert sibling
                assert not face.mapToItem(None,ink).intersects(sibling.mapToItem(None,sibling.boundingRect()))
            assert abs(scale-min((envelope.width()-4)/art.width(),(envelope.height()-4)/art.height()))<.001
            # All four painted mid-edge samples differ from the surrounding
            # background. Native pixels confirm the molded shell is not
            # lost at a delegate boundary.
            img=w.grabWindow()
            scene=face.mapToItem(None,ink)
            for x,y,dx,dy in [(scene.center().x(),scene.top()+1,0,-5),
                (scene.center().x(),scene.bottom()-2,0,5),
                (scene.left()+1,scene.center().y(),-5,0),
                (scene.right()-2,scene.center().y(),5,0)]:
                assert 0<=int(x+dx)<img.width() and 0<=int(y+dy)<img.height(),(scene,x,y)
                assert img.pixel(int(x),int(y))!=img.pixel(int(x+dx),int(y+dy)),(scene,x,y)
        assert_full_cassette()
        assert get("passiveCarrierFilenameInk").property("text")=="Report.txt"
        printed_doc=get("passiveCarrierFilenameInk")
        square=printed_doc.parentItem().parentItem()
        assert square.property("squareDocument") and square.property("faceCornerRadius")==0
        for i in range(3):
            tile=get("shelfFile_"+str(i))
            assert tile.property("activeBorderWidth")==0
            assert tile.property("fillColor").alpha()==0
        if os.environ.get("CREDENZA_GALLERY_SCREENSHOT"):
            w.grabWindow().save(os.environ["CREDENZA_GALLERY_SCREENSHOT"])
        meter=layout.findChild(QObject,"credenzaFolderMeter")
        w.seedFolderReceipt()
        QTest.qWait(100)
        assert not get("shelfGridFolderTotal_1") and w.currentFolderSize()=="4.00 KiB"
        assert get("mediaCassetteSizeInk").property("text")=="4.00 KiB ON DISK"
        click("shelfFile_1");assert layout.property("selectedPath")=="/fixture/Album"
        click("shelfViewList")
        assert layout.property("viewMode")==0 and get("shelfRowFolderTotal_1").property("text")=="4.00 KiB"
        click("shelfViewGrid");assert get("shelfGridFolderTotal_1").property("text")=="4.00 KiB", (get("shelfGridFolderTotal_1").property("text"),meter.property("results"),w.measuredKey(),w.currentFolderSize())
        click("shelfViewGallery");w.setWidth(950);w.setHeight(700);QTest.qWait(200)
        assert layout.property("viewMode")==2 and get("shelfEntryCarrier_0").property("galleryPrintReady")
        assert layout.property("selectedPath")=="/fixture/Album"
        assert_full_cassette()
        assert_full_disc()
        assert not any(get("shelfEntryExternalName_"+str(i)) for i in range(3))
        if os.environ.get("CREDENZA_GALLERY_SCREENSHOT"):
            w.grabWindow().save(os.environ["CREDENZA_GALLERY_SCREENSHOT"]+".wide.png")
        # Actual focused native keyboard navigation, no host filesystem action.
        def key(code,mods=Qt.NoModifier):
            QTest.keyClick(w,code,mods);QTest.qWait(100)
        def selected():return layout.property("selectedPath")
        click("shelfFile_1")
        assert layout.property("browseKeyboardAvailable")
        key(Qt.Key_Home);assert selected()=="/fixture/Alpha.mp3"
        key(Qt.Key_Right);assert selected()=="/fixture/Album"
        key(Qt.Key_Return);assert w.property("directory")=="/fixture/Album" and not selected()
        key(Qt.Key_Down);assert selected()=="/fixture/Album/Inner.txt" and w.property("opened")==0
        key(Qt.Key_Return);assert w.property("opened")==1
        key(Qt.Key_Backspace);assert w.property("directory")=="/fixture"
        key(Qt.Key_Right,Qt.AltModifier);assert w.property("directory")=="/fixture/Album"
        key(Qt.Key_Up,Qt.AltModifier);assert w.property("directory")=="/fixture"
        key(Qt.Key_Left,Qt.AltModifier);assert w.property("directory")=="/fixture/Album"
        key(Qt.Key_Right,Qt.AltModifier);assert w.property("directory")=="/fixture"
        key(Qt.Key_Left,Qt.ShiftModifier);assert layout.property("viewMode")==1
        key(Qt.Key_Left,Qt.ShiftModifier);assert layout.property("viewMode")==0
        key(Qt.Key_Home);assert selected()=="/fixture/Alpha.mp3"
        key(Qt.Key_J);assert selected()=="/fixture/Album"
        key(Qt.Key_K);assert selected()=="/fixture/Alpha.mp3"
        key(Qt.Key_End);assert selected()=="/fixture/Report.txt"
        key(Qt.Key_PageUp);assert selected()=="/fixture/Alpha.mp3"
        key(Qt.Key_PageDown);assert selected()=="/fixture/Report.txt"
        key(Qt.Key_F2);assert w.property("editKind")=="rename" and w.property("editPath")=="/fixture/Report.txt"
        assert get("shelfEditName").hasActiveFocus()
        key(Qt.Key_Left);key(Qt.Key_Backspace)
        assert selected()=="/fixture/Report.txt" and w.property("directory")=="/fixture"
        key(Qt.Key_Escape);assert not layout.property("editAction")
        assert layout.property("browseKeyboardAvailable")
        key(Qt.Key_N,Qt.ControlModifier|Qt.ShiftModifier);assert w.property("editKind")=="mkdir"
        key(Qt.Key_Escape);assert not layout.property("editAction")
        key(Qt.Key_F,Qt.ControlModifier);assert get("shelfFilesFilter").hasActiveFocus()
        key(Qt.Key_A);key(Qt.Key_L);key(Qt.Key_Backspace)
        assert layout.property("fileFilter")=="a"
        assert w.property("opened")==1 and w.property("directory")=="/fixture"
        key(Qt.Key_Return);assert not layout.property("filterEditing")
        layout.setProperty("fileFilter","")
        key(Qt.Key_F5);assert w.property("refreshed")>=1
        key(Qt.Key_Tab);assert layout.property("compactPane")=="details"
        key(Qt.Key_Tab);assert layout.property("compactPane")=="places"
        key(Qt.Key_Return);assert layout.property("compactPane")=="explorer"
        w.setWidth(520);w.setHeight(550);QTest.qWait(150)
        key(Qt.Key_Tab,Qt.ShiftModifier);assert layout.property("compactPane")=="places"
        key(Qt.Key_Tab);assert layout.property("compactPane")=="explorer"
        key(Qt.Key_Right,Qt.ShiftModifier);assert layout.property("viewMode")==1
        key(Qt.Key_Right,Qt.ShiftModifier);assert layout.property("viewMode")==2
        key(Qt.Key_Home);assert selected()=="/fixture/Alpha.mp3"
        key(Qt.Key_Down);assert selected()=="/fixture/Report.txt"
        key(Qt.Key_Up);assert selected()=="/fixture/Alpha.mp3"
        print("CREDENZA_KEYBOARD_NATIVE_PASS // actual Apollo and file-manager keys, exact history/selection, input custody, compact/wide") 
        prefs.sync()
        print("CREDENZA_GALLERY_VIEW_NATIVE_PASS // actual pointer list/grid/printed gallery, same selected file/folder, measured caption, compact/wide")
    w.close()
