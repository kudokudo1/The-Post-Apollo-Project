#!/usr/bin/env python3
"""Actual Credenza gallery + Eject pointer, exact synthetic photo proofs and loose print."""
import os,json,tempfile,subprocess,sys,base64,io
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PIL import Image,ImageDraw
from PySide6.QtCore import QUrl,QPoint,QPointF,QObject,Qt,QCoreApplication
from PySide6.QtGui import QGuiApplication,QWheelEvent
from PySide6.QtQml import QQmlComponent,QQmlEngine
from PySide6.QtQuick import QQuickWindow,QQuickItem
from PySide6.QtTest import QTest
repo=Path(__file__).resolve().parents[2]
app=QGuiApplication([])
def ns(n):
    return f"{n//10**9}.{n%10**9:09d}"
def row(path):
    st=path.stat()
    return dict(name=path.name,path=str(path),kind="f",isDir=False,_fileRecord=True,permissions="-rw-------",
                identity=[str(st.st_dev),str(st.st_ino)],sizeBytes=st.st_size,modifiedExact=ns(st.st_mtime_ns),changeExact=ns(st.st_ctime_ns))
def proof(r):
    cmd=[sys.executable,"-B",str(repo/"scripts/media/credenza_disc_source.py"),"photo-disc",r["path"],str(Path(r["path"]).parent),*r["identity"],str(r["sizeBytes"]),r["modifiedExact"],r["changeExact"]]
    return json.loads(subprocess.check_output(cmd,text=True))
def walk(item):
    yield item
    for c in item.childItems():yield from walk(c)
with tempfile.TemporaryDirectory() as temp_raw:
    temp=Path(temp_raw);home=temp/"home";home.mkdir()
    # Synthetic original images only: dominant warm/cool and visible color patch.
    png=home/"Warm.png";jpg=home/"Cool.jpeg"
    im=Image.new("RGB",(2400,1600),(187,109,62));d=ImageDraw.Draw(im);d.rectangle((375,330,1087,730),fill=(245,206,86));im.save(png)
    im=Image.new("RGB",(240,320),(25,58,95));d=ImageDraw.Draw(im);d.rectangle((60,100,180,196),fill=(44,125,162));im.save(jpg,quality=95)
    pp=home/"Portrait.png";im=Image.new("RGB",(180,260),(172,94,55));ImageDraw.Draw(im).rectangle((35,35,120,120),fill=(230,196,83));im.save(pp)
    lj=home/"Landscape.jpg";im=Image.new("RGB",(340,200),(30,70,105));ImageDraw.Draw(im).rectangle((65,35,160,105),fill=(50,120,150));im.save(lj,quality=95)
    rows=[row(png),row(jpg),row(pp),row(lj),dict(name="Alpha.mp3",path=str(home/"Alpha.mp3"),kind="f",isDir=False,_fileRecord=True,permissions="-rw-------",sizeBytes=1234),
          dict(name="Album",path=str(home/"Album"),kind="d",isDir=True,_fileRecord=True,permissions="drwx------",identity=["1","2"],changeExact="5.0")]
    # Exact proof keeps original metadata-only recheck; no source contents are copied.
    warm,cool,portrait,landscape=[proof(r) for r in rows[:4]]
    all_proofs=[warm,cool,portrait,landscape]
    assert warm["photo"]["palette"]=="cream" and cool["photo"]["palette"]=="cool"
    assert [(p["photo"]["sourceWidth"],p["photo"]["sourceHeight"]) for p in all_proofs]==[(2400,1600),(240,320),(180,260),(340,200)]
    exif=Image.Exif();exif[274]=6
    oriented=temp/"oriented";oriented.mkdir();rotated=oriented/"Turned.jpg";Image.new("RGB",(640,480),"orange").save(rotated,exif=exif)
    orientation=proof(row(rotated))["photo"];assert (orientation["sourceWidth"],orientation["sourceHeight"])==(480,640) and orientation["width"]<orientation["height"]
    for p,r in zip(all_proofs,rows):
        with Image.open(io.BytesIO(base64.b64decode(p["photo"]["png"]))) as image:
            assert image.size==(p["photo"]["width"],p["photo"]["height"])
        assert p["path"]==r["path"]
        check=json.loads(subprocess.check_output([sys.executable,"-B",str(repo/"scripts/media/credenza_disc_source.py"),"disc-recheck",p["path"],p["folder"],p["identity"]],text=True))
        assert check["identity"]==p["identity"] and "photo" not in check
    # Classification and strict file admission: no new decoder for a renamed
    # format, no link traversal, no thumbnail on metadata-only issuance.
    extra=temp/"extra";extra.mkdir()
    alpha=extra/"Transparent.png"
    Image.new("RGBA",(32,32),(0,0,255,0)).save(alpha)
    assert proof(row(alpha))["photo"]["palette"]=="cream"
    bright=extra/"Bright.png";Image.new("RGB",(32,32),(170,220,245)).save(bright)
    assert proof(row(bright))["photo"]["palette"]=="cream"
    wrong=extra/"Wrong.png";Image.new("RGB",(32,32),"blue").save(wrong,format="JPEG")
    assert proof(row(wrong))["photo"] is None
    link=extra/"Link.png";link.symlink_to(png)
    try:proof(row(link))
    except subprocess.CalledProcessError:pass
    else:raise AssertionError("symlink accepted")
    ordinary=json.loads(subprocess.check_output([sys.executable,"-B",str(repo/"scripts/media/credenza_disc_source.py"),"disc",rows[0]["path"],str(home),*rows[0]["identity"],str(rows[0]["sizeBytes"]),rows[0]["modifiedExact"]],text=True))
    assert "photo" not in ordinary
    qs=temp/"Quickshell";ios=qs/"Io";ios.mkdir(parents=True)
    (qs/"qmldir").write_text("module Quickshell\nScope 1.0 Scope.qml\nsingleton Quickshell 1.0 Quickshell.qml\n")
    (qs/"Scope.qml").write_text("import QtQuick\nItem { width:0; height:0 }\n")
    (qs/"Quickshell.qml").write_text('pragma Singleton\nimport QtQuick\nQtObject { function env(key) { return key==="HOME"?'+json.dumps(str(home))+':"" } function shellPath(path) { return '+json.dumps(str(repo)+"/")+'+path } function execDetached(command) {} }\n')
    (ios/"qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nStdioCollector 1.0 StdioCollector.qml\n")
    (ios/"StdioCollector.qml").write_text('import QtQuick\nQtObject { property string text:"";signal streamFinished() }\n')
    (ios/"Process.qml").write_text("""import QtQuick
QtObject {
  id:p;property bool running:false;property var command:[];property var stdout:null;property var stderr:null;property int starts:0
  signal exited(int code,int status)
  function exec(argv){if(running)throw Error("overlap");command=argv;starts++;if(stdout)stdout.text="";running=true}
  function finish(code,value){if(stdout)stdout.text=value;running=false;exited(code,0)}
}""")
    owner=(repo/"widgets/CredenzaW.qml").read_text()
    exact=owner[owner.index("    function setOutCredenzaFile(row)"):owner.index("    function setOutCredenzaCassette(row)")]
    deck_source=(repo/"widgets/MediaDeckW.qml").read_text()
    deck_issue=deck_source[deck_source.index("    function setOutCredenzaFile(file, port)"):deck_source.index("    function setOutCredenzaCassette(proof, port)")]
    deck_return=deck_source[deck_source.index("    function returnCredenzaMedia(packet,port,position)"):deck_source.index("    function returnTrashCarrier",deck_source.index("    function returnCredenzaMedia(packet,port,position)"))]
    admission=owner[owner.index("    function exactDiscTarget("):owner.index("    property var pendingCd:")]
    offer=owner[owner.index("    function offerTopVoice("):owner.index("    Process {\n        id:shelfTopVerify")]
    loose=(repo/"widgets/MediaDeckEjectedTakeDisc.qml").read_text()
    start=loose.index("                    PassiveFileCarrierFace {");end=loose.index("                    MediaFormatIcon {",start)
    face=loose[start:end]
    paint_transform=loose[loose.index("                    rotation: layer.photoCarrier"):loose.index("                    Image {",loose.index("                    rotation: layer.photoCarrier"))]
    grip=loose[loose.index("        MouseArea {\n            id: discGrip"):loose.rfind("    }\n}")]
    transport=loose[loose.index("    readonly property bool photoCarrier:"):loose.index("    component DiscInputFace:")]
    look=loose[loose.index("    Loader {\n        id:photoLookLoader"):loose.index("    MouseArea {\n        id: liftGrip")].replace("anchors.fill:parent;","parent:root.contentItem;anchors.fill:parent;")
    launch=loose[loose.index("    function launchUpward("):loose.index("    function launchOptical(")]
    retire=loose[loose.index("    function retireExact("):loose.index("    function launch(kind")]
    fall=loose[loose.index("    NumberAnimation {\n        id: discFall"):loose.index("    NumberAnimation {\n        id: edgeMouthReveal")]
    # Use the actual loose carrier presentation block; the compositor window
    # and the ejected layer's receipt owner are synthetic to avoid live custody.
    qml=f'''import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Io
import "{(repo/"widgets").as_uri()}"
import "{(repo/"components").as_uri()}"
import "{(repo/"components/PhysicalPhotoPrintPolicy.js").as_uri()}" as Photo
import "{(repo/"widgets/MediaDeckOpticalDropGeometry.js").as_uri()}" as DiscGeometry
import "{(repo/"widgets/MediaDeckLooseDiscWheel.js").as_uri()}" as DiscWheel
import "{(repo/"widgets/CredenzaMediaSlotPolicy.js").as_uri()}" as ShelfTop
import "{(repo/"widgets/CredenzaMediaSlotPolicy.js").as_uri()}" as TopSlot
import "{(repo/"widgets/MediaDeckSourceReturnPolicy.js").as_uri()}" as SourceReturn
import "{(repo/"components/MediaFormatArtwork.js").as_uri()}" as MediaFormats
Window {{
 id:root;width:1080;height:690;visible:true;color:"#16051f"
 property bool menuOpen:true
 property bool soulPickerActive:false
 property bool fileOutletAvailable:true
 property var topMediaPacket:null
 property var topPort:({{visible:true,screen:screen,point:Qt.point(140,300),aperture:mouth.openingWidth}})
 property var pendingDisc:null
 property var pendingCd:null
 property var pendingTape:null
 property var pendingCassetteIssue:null
 property var pendingCassetteReturn:null
 property var topMediaPreview:null
 property string topMediaFeedback:""
 property var returnedReceipt:null
 property bool admitted:false
 property real issuedDiameter:0
 {admission}
 {offer}
 function admitPhoto(){{
    const exact=layer.disc;token.x=topPort.point.x-token.width/2;token.y=topPort.point.y-token.height/2;
    return offerTopVoice(layer,exact,layer.parkedRect,false)&&offerTopVoice(layer,exact,layer.parkedRect,true);
 }}
 function reEject(){{returnedReceipt=topMediaPacket?.media;return ejectCredenzaMedia(topMediaPacket);}}
 property var pendingFileOutlet:null
 property string fileOutletFeedback:""
 property var looseProof:null
 property int issued:0
 property int mouthReturns:0
 property int mouthEjects:0
 property int looseReturns:0
 property int moves:0
 property int drops:0
 property var returnedPhoto:null
 property real entryAngle:-1
 property real entryMouth:0
 property var shelfMediaDeck:QtObject {{
   property var screen:root.screen
   property var shelfTopPacket:root.topMediaPacket
   property var desktopMedia:QtObject{{property bool startupDone:true;property var rows:[]}}
   property var trashMediaPortOwner:null
   property real physicalDiscFullDiameter:195
   property var ejectedTakeDisc:QtObject {{
      function issueCredenzaMedia(receipt,port,position,diameter=receipt.diameter){{
         root.looseProof=receipt.shelfFile;
         layer.disc=null;layer.looseFaceAngle=0;
         if(!layer.launchUpward(receipt,port.point,position,diameter))return false;
         root.entryAngle=layer.photoTransportAngle;root.entryMouth=layer.upwardMouthY;
         root.issuedDiameter=diameter;root.issued++;return true
      }}
   }}
   {deck_issue}
   {deck_return}
 }}
 {exact}
 QtObject {{
   id:ordinaryFiles;property string currentDir:{json.dumps(str(home))}
   property string homeDir:currentDir;property string browseRowsDirectory:currentDir
   property bool scanLoading:false;property string scanError:"";property var measuredDirectoryIdentity:[]
   property var entries:{json.dumps(rows)}
   function parentPath(p){{return "/"}}
   function humanBytes(n){{return n+" B"}}
   function modifiedText(r){{return ""}}
   function refreshBrowse(){{}}
 }}
 CredenzaExplorerLayout {{
   id:fileBody;objectName:"actualPhotoGallery";x:0;y:0;width:parent.width-300;height:parent.height
   filesView:true;unifiedBrowser:true;storageActive:true;fileProvider:ordinaryFiles;gridMode:true;galleryMode:true
   fileOutletAvailable:true
   onFileOutletRequested:row=>root.setOutCredenzaFile(row)
 }}
 Item {{
   x:root.width-290;y:15;width:280;height:310
   id:layer;objectName:"photoLooseLayer"
   property var disc:null
   onDiscChanged:if(!disc)photoLookOpen=false
   property bool empty:!disc&&!discGrip.pressed&&!inDiscTransfer
   property var output:root.screen
   readonly property rect parkedRect:Qt.rect(token.x,token.y,token.width,token.height)
   {transport}
   {look}
   {launch}
   {retire}
   {fall}
   property var liftRequested:null
   QtObject{{id:stockFace;property int status:Image.Null}}
   property bool desktopSaveHeld:false
   property bool desktopSaveIdle:true
   property bool sourceReturnPending:false
   property bool sourceReturnRequired:true
   property bool pilePickable:true
   property bool inDiscTransfer:false
   property real upwardMouthY:0
   property real downwardMouthY:0
   property bool directRecorderEject:false
   property real looseFaceAngle:0
   property string ejectPile:""
   property point discGrabOffset
   property var parkedOutput:root.screen
   property var contentItem:layer
   function sourceReturnRequested(exact){{root.returnedPhoto=exact.shelfFile;root.looseReturns++}}
   function discMoved(exact,point){{if(exact===disc)root.moves++}}
   function discReleased(exact,point){{if(exact===disc)root.drops++}}
   QtObject{{id:discSlide;property bool running:false;function stop(){{}}}}
   QtObject{{id:edgeMouthReveal;function stop(){{}}}}
   Item{{id:token;x:0;y:0;width:120;height:width
     Item{{objectName:"actualPhotoMotionFace";anchors.fill:parent;
       {paint_transform}
       {face}
     }}
     {grip}
   }}
 }}
 Item {{
   x:root.width-290;y:510;width:130;height:130
   PassiveFileCarrierFace {{
     objectName:"photoOldSizeWitness";anchors.fill:parent
     photoPrintEnabled:true;fileName:root.looseProof?.name??"";photo:root.looseProof?.photo??null
   }}
 }}
 MediaDeckOpticalSourceCartridge {{
   id:mouth;objectName:"photoActualMouth";x:root.width-290;y:330;width:258
   outwardUp:true;seatExposureLimit:64
   packet:root.looseProof?({{kind:"cd",media:{{kind:"shelf-file",name:root.looseProof.name,extension:root.looseProof.extension,shelfFile:root.looseProof}},diameter:root.issuedDiameter,label:root.looseProof.name,returnable:true}}):null
   onInsertRequested:exact=>{{if(exact===packet)root.mouthReturns++}}
   onEjectRequested:exact=>{{if(exact===packet)root.mouthEjects++}}
 }}
}}
'''
    engine=QQmlEngine();engine.addImportPath(str(temp));component=QQmlComponent(engine)
    component.setData(qml.encode(),QUrl.fromLocalFile(str(repo/"tests/fixtures/CredenzaPhotoFixture.qml")))
    assert component.isReady(),component.errorString()
    w=component.create();assert w;QTest.qWait(200)
    layout=w.findChild(QObject,"actualPhotoGallery")
    worker=w.findChild(QObject,"credenzaPhotoThumbnailWorker")
    assert worker
    def pump(proc):
        assert proc.property("running")
        argv=proc.property("command").toVariant() if hasattr(proc.property("command"),"toVariant") else proc.property("command")
        result=subprocess.run(list(argv),text=True,capture_output=True)
        proc.finish(result.returncode,result.stdout);QTest.qWait(150)
    def wait_started():
        for _ in range(60):
            if worker.property("running"):return
            QTest.qWait(50)
        raise AssertionError("visible photo queue did not start")
    wait_started()
    layout.setProperty("galleryMode",False);QTest.qWait(90)
    pump(worker);QTest.qWait(170)
    assert not worker.property("running") and worker.property("starts")==1
    layout.setProperty("galleryMode",True)
    for i in range(4):wait_started();pump(worker)
    assert worker.property("starts")==5 and not worker.property("running")
    def named(name,parent=None):
        return next((x for x in walk(parent or w.contentItem()) if x.objectName()==name and x.isVisible()),None)
    def tile(index):
        grid=named("shelfOrdinaryEntries")
        origin=grid.property("originY")
        y=origin+(index//grid.property("galleryColumnCount"))*grid.property("cellHeight")
        grid.setProperty("contentY",min(max(origin,y-10),origin+max(0,grid.property("contentHeight")-grid.height())))
        QTest.qWait(110)
        return named("shelfFile_"+str(index))
    def click(item):
        assert item
        QTest.mouseClick(w,Qt.LeftButton,pos=item.mapToScene(QPointF(item.width()/2,item.height()/2)).toPoint());QTest.qWait(130)
    def print_item(parent):
        paper=named("physicalPhotoPaper",parent);aperture=named("physicalPhotoAperture",parent)
        image=named("physicalPhotoImage",parent);lip=named("photoPaperUnderside",parent)
        assert paper and aperture and image and lip
        assert image.isVisible()
        return paper,aperture,image,lip
    for width in (1080,880):
        w.setWidth(width);QTest.qWait(150)
        for row_index,expected,instant,wide in ((0,"#fff4dc",True,True),(1,"#dcf3fa",False,False),(2,"#fff4dc",True,False),(3,"#dcf3fa",False,True)):
            paper,aperture,image,lip=print_item(tile(row_index))
            assert paper.property("color").name()==expected
            assert abs(aperture.x()-aperture.y())<.01
            assert abs(aperture.x()/paper.width()-5.83/88.47)<.002
            bottom=paper.height()-aperture.y()-aperture.height()
            assert abs(bottom/aperture.y()-(22.75/5.83 if instant else 1))<.04
            assert bool(named("photoInstantGloss",tile(row_index)))==instant
            seam=named("photoInstantSeam",tile(row_index));assert bool(seam)==instant
            if seam:assert abs(seam.y()-aperture.y()-aperture.height()-aperture.x())<.01
            assert (paper.width()>paper.height())==wide
            if instant and not wide:
                assert abs(paper.width()/paper.height()-88.47/107.52)<.002
                assert abs(aperture.width()/aperture.height()-76.81/78.94)<.002
            emboss=named("photoFrameEmboss",tile(row_index))
            assert emboss and named("photoTransparentLaminate",tile(row_index))
            output=os.environ.get("CREDENZA_PHOTO_SCREENSHOT")
            grab=emboss.grabToImage();QTest.qWait(70);texture=grab.image()
            assert not texture.isNull()
            assert any(texture.pixelColor(x,y).alpha()>0 for x in range(3,texture.width()-3) for y in range(1,max(2,int(aperture.y())-1)))
            assert texture.pixelColor(texture.width()//2,int(aperture.y()+aperture.height()/2)).alpha()==0
            assert lip.y()>paper.y() and lip.height()==paper.height()
            assert paper.mapToItem(tile(row_index),QPointF(0,0)).x()>=0
            p=image.mapToScene(QPointF(image.width()/2,image.height()/2)).toPoint()
            rgb=w.grabWindow().pixelColor(p)
            assert (rgb.red()>rgb.blue() if instant else rgb.blue()>rgb.red()),rgb.name()
        assert tile(4) and named("shelfEntryCarrier_4",tile(4))
        assert tile(5) and named("shelfGalleryPhysicalCassette",tile(5))
    w.setWidth(1080);w.setHeight(690);QTest.qWait(400)
    sizes=[];renders=[]
    for i,expected in enumerate(all_proofs):
        click(tile(i));assert layout.property("selectedPath")==expected["path"],(i,layout.property("selectedPath"),expected["path"],tile(i).mapToScene(QPointF(tile(i).width()/2,tile(i).height()/2)))
        click(named("shelfSetOutEject"))
        # Exact production Eject handler started its real selected-file proof.
        proc=next(p for p in w.findChildren(QObject) if p.property("running") is True and p is not worker)
        pump(proc)
        live=w.property("looseProof").toVariant() if hasattr(w.property("looseProof"),"toVariant") else w.property("looseProof")
        assert live==expected
        assert w.property("issued")==2*i+1
        wide=expected["photo"]["width"]>expected["photo"]["height"]
        assert w.property("entryMouth")>0 and abs(w.property("entryAngle")-(90 if wide else 0))<.01
        QTest.qWait(350)
        layer=w.findChild(QObject,"photoLooseLayer")
        assert layer.property("upwardMouthY")==0 and abs(layer.property("photoTransportAngle"))<.01
        loose_item=named("mediaDeckPassiveFileCarrier")
        paper,aperture,image,lip=print_item(loose_item)
        assert image.property("source").toString().endswith(expected["photo"]["png"])
        d=w.property("issuedDiameter");sizes.append(d)
        assert 130<d<=w.findChild(QObject,"photoActualMouth").property("openingWidth")
        if i==0:
            assert d==int(w.findChild(QObject,"photoActualMouth").property("openingWidth"))
            assert 0 < d-paper.width() <=14,(d,paper.width())
        old=named("photoOldSizeWitness");assert old
        def capture(item):
            g=item.grabToImage();QTest.qWait(100)
            im=g.image();assert not im.isNull();return im
        if os.environ.get("CREDENZA_PHOTO_SCREENSHOT"):
            for name,item in (("new",loose_item),("old",old)):
                image_capture=capture(item)
                assert image_capture.save(os.environ["CREDENZA_PHOTO_SCREENSHOT"]+f".{i}.{name}.png")
        output=os.environ.get("CREDENZA_PHOTO_SCREENSHOT")
        if i==0:
            before_rect=layer.property("parkedRect")
            pos=paper.mapToScene(QPointF(paper.width()/2,paper.height()/2)).toPoint()
            wheel=QWheelEvent(QPointF(pos),QPointF(pos),QPoint(0,0),QPoint(0,120),Qt.NoButton,Qt.NoModifier,Qt.ScrollUpdate,False)
            QCoreApplication.sendEvent(w,wheel);QTest.qWait(200)
            assert abs(layer.property("looseFaceAngle")-20)<.01 and layer.property("parkedRect").width()==before_rect.width()
            # Shift-left opens an actual independent view, no drag or transfer.
            before_rect=layer.property("parkedRect");before_drops=w.property("drops")
            center=paper.mapToScene(QPointF(paper.width()/2,paper.height()/2)).toPoint()
            QTest.mouseClick(w,Qt.LeftButton,Qt.ShiftModifier,center);QTest.qWait(180)
            assert layer.property("photoLookOpen") and w.property("drops")==before_drops and layer.property("parkedRect")==before_rect
            view=named("mediaDeckPhotoLook");assert view
            look_proc=view.findChild(QObject,"mediaDeckPhotoLookWorker")
            assert look_proc and look_proc.property("running"),(view.property("exactPhoto"),view.property("feedback"),view.property("source"),view.property("media"),layer.property("disc"),look_proc)
            assert list(look_proc.property("command").toVariant())[3]=="photo-look"
            pump(look_proc);QTest.qWait(200)
            magnified=named("mediaDeckMagnifiedPhoto");assert magnified and magnified.rotation()==-13 and magnified.width()>400
            large=view.property("largePhoto").toVariant();assert max(large["width"],large["height"])==1200 and large["sourceWidth"]==2400
            preview_image=named("physicalPhotoImage",magnified)
            assert preview_image.property("source").toString().endswith(large["png"])
            if os.environ.get("CREDENZA_PHOTO_SCREENSHOT"):w.grabWindow().save(os.environ["CREDENZA_PHOTO_SCREENSHOT"]+".look.png")
            QTest.mouseClick(w,Qt.LeftButton,Qt.NoModifier,QPoint(20,20));QTest.qWait(160)
            assert not layer.property("photoLookOpen") and layer.property("parkedRect")==before_rect and layer.property("looseFaceAngle")==20
            # Restore resting angle for the prior transport baseline witness.
            center=paper.mapToScene(QPointF(paper.width()/2,paper.height()/2)).toPoint()
            QCoreApplication.sendEvent(w,QWheelEvent(QPointF(center),QPointF(center),QPoint(0,0),QPoint(0,-120),Qt.NoButton,Qt.NoModifier,Qt.ScrollUpdate,False));QTest.qWait(180)
            assert abs(layer.property("looseFaceAngle"))<.01
        # Actual shared mouth receives exact middle/right actions on photo grip;
        # clicking the non-paper side of the exposed hull must not feed.
        mouth=named("photoActualMouth");assert mouth.property("photoPacket")
        assert abs(mouth.property("photoSeatAngle")-(90 if wide else 0))<.01
        band=mouth.exposedBand(4,8)
        y=band.y()+band.height()/2
        def mouth_click(x,button):
            QTest.mouseClick(w,button,pos=mouth.mapToScene(QPointF(x,y)).toPoint());QTest.qWait(60)
        before=w.property("mouthReturns")
        mouth_click(1,Qt.MiddleButton);assert w.property("mouthReturns")==before
        mouth_click(band.x()+band.width()/2,Qt.MiddleButton);assert w.property("mouthReturns")==before+1
        before=w.property("mouthEjects")
        mouth_click(band.x()+band.width()/2,Qt.RightButton);assert w.property("mouthEjects")==before+1
        # The real loose MouseArea right click forwards exactly the frozen
        # source receipt, not a photo-specific dismiss or altered identity.
        QTest.mouseClick(w,Qt.RightButton,pos=paper.mapToScene(QPointF(paper.width()/2,paper.height()/2)).toPoint());QTest.qWait(70)
        assert w.property("looseReturns")==i+1
        returned=w.property("returnedPhoto");returned=returned.toVariant() if hasattr(returned,"toVariant") else returned
        assert returned==expected
        # Real shared pickup/drop handler, not a photo-specific action.
        center=paper.mapToScene(QPointF(paper.width()/2,paper.height()/2)).toPoint()
        before=w.property("drops")
        QTest.mousePress(w,Qt.LeftButton,pos=center)
        QTest.mouseMove(w,center+QPoint(19,18),40)
        QTest.qWait(60)
        assert abs(layer.property("photoLiftRoll"))>0 and abs(layer.property("photoLiftPitch"))>0
        assert abs(named("actualPhotoMotionFace").rotation()-layer.property("photoTransportAngle"))>0
        QTest.mouseRelease(w,Qt.LeftButton,pos=center+QPoint(19,18));QTest.qWait(60)
        assert w.property("drops")==before+1 and w.property("moves")>0
        for _ in range(20):
            QTest.qWait(50)
            if abs(layer.property("photoLiftRoll"))<.01 and abs(layer.property("photoLiftPitch"))<.01:break
        assert abs(layer.property("photoLiftRoll"))<.01 and abs(layer.property("photoLiftPitch"))<.01
        # Existing slot hover owner may flip this exact print sideways; exit
        # clears the pose without changing its receipt.
        layer.setProperty("photoMouthPreview",True)
        for _ in range(25):
            QTest.qWait(50)
            if abs(layer.property("photoTransportAngle")-(90 if wide else 0))<.01:break
        assert abs(layer.property("photoTransportAngle")-(90 if wide else 0))<.01,(i,layer.property("photoTransportAngle"),layer.property("photoMouthPreview"),layer.property("landscapePhoto"))
        layer.setProperty("photoMouthPreview",False)
        for _ in range(25):
            QTest.qWait(50)
            if abs(layer.property("photoTransportAngle"))<.01:break
        assert abs(layer.property("photoTransportAngle"))<.01
        assert w.admitPhoto(),w.property("topMediaFeedback")
        check_proc=next(p for p in w.findChildren(QObject) if p.property("running") is True and p is not worker)
        pump(check_proc)
        seated=w.property("topMediaPacket").toVariant();assert seated["media"]["shelfFile"]==expected and seated["diameter"]==d
        assert not layer.property("disc")
        assert w.reEject()
        QTest.qWait(350)
        assert w.property("issuedDiameter")==d and layer.property("disc").toVariant()==seated["media"]
    assert sizes[0]>max(sizes[1:]) and sizes[3]>sizes[2],sizes
    print("PHOTO_PHYSICAL_DIAMETERS",sizes)
    # Replacing the original cannot be mistaken for the exact returned object.
    jpg.rename(home/"Cool-original.jpeg")
    Image.new("RGB",(4,4),"black").save(jpg)
    rejected=subprocess.run([sys.executable,"-B",str(repo/"scripts/media/credenza_disc_source.py"),"disc-recheck",cool["path"],cool["folder"],cool["identity"]],capture_output=True)
    assert rejected.returncode!=0
    rejected_look=subprocess.run([sys.executable,"-B",str(repo/"scripts/media/credenza_disc_source.py"),"photo-look",cool["path"],cool["folder"],cool["identity"]],capture_output=True)
    assert rejected_look.returncode!=0
    if os.environ.get("CREDENZA_PHOTO_SCREENSHOT"):
        w.grabWindow().save(os.environ["CREDENZA_PHOTO_SCREENSHOT"])
    # Exit from this disposable fixture without any live transfer.
    w.close()
print("CREDENZA_PHOTO_NATIVE_PASS gallery actual Eject and exact backend, actual loose print, cream/cool, PNG laminate / equal JPEG, real pixel and geometry")
