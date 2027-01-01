#!/usr/bin/env python3
"""Actual Credenza gallery + Eject pointer, exact synthetic photo proofs and loose print."""
import os,json,tempfile,subprocess,sys,base64,io
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PIL import Image,ImageDraw
from PySide6.QtCore import QUrl,QPoint,QPointF,QObject,Qt
from PySide6.QtGui import QGuiApplication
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
    im=Image.new("RGB",(320,240),(187,109,62));d=ImageDraw.Draw(im);d.rectangle((50,50,145,110),fill=(245,206,86));im.save(png)
    im=Image.new("RGB",(240,320),(25,58,95));d=ImageDraw.Draw(im);d.rectangle((60,100,180,196),fill=(44,125,162));im.save(jpg,quality=95)
    pp=home/"Portrait.png";im=Image.new("RGB",(180,260),(172,94,55));ImageDraw.Draw(im).rectangle((35,35,120,120),fill=(230,196,83));im.save(pp)
    lj=home/"Landscape.jpg";im=Image.new("RGB",(340,200),(30,70,105));ImageDraw.Draw(im).rectangle((65,35,160,105),fill=(50,120,150));im.save(lj,quality=95)
    rows=[row(png),row(jpg),row(pp),row(lj),dict(name="Alpha.mp3",path=str(home/"Alpha.mp3"),kind="f",isDir=False,_fileRecord=True,permissions="-rw-------",sizeBytes=1234),
          dict(name="Album",path=str(home/"Album"),kind="d",isDir=True,_fileRecord=True,permissions="drwx------",identity=["1","2"],changeExact="5.0")]
    # Exact proof keeps original metadata-only recheck; no source contents are copied.
    warm,cool,portrait,landscape=[proof(r) for r in rows[:4]]
    all_proofs=[warm,cool,portrait,landscape]
    assert warm["photo"]["palette"]=="cream" and cool["photo"]["palette"]=="cool"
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
    loose=(repo/"widgets/MediaDeckEjectedTakeDisc.qml").read_text()
    start=loose.index("                    PassiveFileCarrierFace {");end=loose.index("                    MediaFormatIcon {",start)
    face=loose[start:end]
    grip=loose[loose.index("        MouseArea {\n            id: discGrip"):loose.rfind("    }\n}")]
    transport=loose[loose.index("    readonly property bool photoCarrier:"):loose.index("    component DiscInputFace:")]
    launch=loose[loose.index("    function launchUpward("):loose.index("    function launchOptical(")]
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
Window {{
 id:root;width:1080;height:690;visible:true;color:"#16051f"
 property bool menuOpen:true
 property bool soulPickerActive:false
 property bool fileOutletAvailable:true
 property var topMediaPacket:null
 property var topPort:({{visible:true,screen:screen}})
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
   function setOutCredenzaFile(proof,port){{
      root.looseProof=proof;
      layer.disc=null;
      const media=Object.freeze({{kind:"shelf-file",name:proof.name,extension:proof.extension,shelfFile:proof,artwork:"",diameter:120}});
      if(!layer.launchUpward(media,Qt.point(75,180),Qt.point(15,18),120))return "REFUSED";
      root.entryAngle=layer.photoTransportAngle;root.entryMouth=layer.upwardMouthY;root.issued++;return "FILE SET OUT"
   }}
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
   id:fileBody;objectName:"actualPhotoGallery";x:0;y:0;width:parent.width-182;height:parent.height
   filesView:true;unifiedBrowser:true;storageActive:true;fileProvider:ordinaryFiles;gridMode:true;galleryMode:true
   fileOutletAvailable:true
   onFileOutletRequested:row=>root.setOutCredenzaFile(row)
 }}
 Item {{
   x:root.width-170;y:30;width:150;height:150
   id:layer;objectName:"photoLooseLayer"
   property var disc:null
   property bool empty:!disc&&!discGrip.pressed&&!inDiscTransfer
   property var output:({{width:150,height:300}})
   {transport}
   {launch}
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
   property var parkedOutput:({{width:root.width,height:root.height}})
   property var contentItem:layer
   function sourceReturnRequested(exact){{root.returnedPhoto=exact.shelfFile;root.looseReturns++}}
   function discMoved(exact,point){{if(exact===disc)root.moves++}}
   function discReleased(exact,point){{if(exact===disc)root.drops++}}
   QtObject{{id:discSlide;property bool running:false;function stop(){{}}}}
   QtObject{{id:edgeMouthReveal;function stop(){{}}}}
   Item{{id:token;x:0;y:0;width:120;height:width
     Item{{anchors.fill:parent;rotation:layer.photoTransportAngle
       {face}
     }}
     {grip}
   }}
 }}
 MediaDeckOpticalSourceCartridge {{
   id:mouth;objectName:"photoActualMouth";x:root.width-170;y:330;width:150
   outwardUp:true;seatExposureLimit:64
   packet:root.looseProof?({{kind:"cd",media:{{kind:"shelf-file",name:root.looseProof.name,extension:root.looseProof.extension,shelfFile:root.looseProof}},diameter:120,label:root.looseProof.name,returnable:true}}):null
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
    def tooth_witness(paper,aperture,instant,save=None):
        emboss=named("photoFrameEmboss",paper);assert emboss
        grab=emboss.grabToImage();QTest.qWait(80);texture=grab.image()
        assert not texture.isNull()
        sx=texture.width()/paper.width();sy=texture.height()/paper.height()
        def alpha(x,y):return texture.pixelColor(int(x*sx),int(y*sy)).alpha()
        for xf in (.2,.5,.8):
            for yf in (.2,.5,.8):
                assert alpha(aperture.x()+aperture.width()*xf,aperture.y()+aperture.height()*yf)==0
        if instant:
            seam=named("photoInstantSeam",paper);gloss=named("photoInstantGloss",paper)
            assert seam and gloss and emboss.z()<gloss.z()<seam.z()
            y0=int((seam.y()+2)*sy);y1=int((paper.height()-2)*sy)
            x0=int(3*sx);x1=int((paper.width()-3)*sx)
            values=[texture.pixelColor(x,y).alpha() for y in range(y0,y1) for x in range(x0,x1)]
            assert values and max(values)>20
            assert max(values)-min(values)>25 and max(values)<235,(paper.width(),min(values),max(values))
            # Actual translucent bottom laminate must not hide the texture.
            final=paper.grabToImage();QTest.qWait(80);rendered=final.image()
            assert not rendered.isNull()
            diff=[]
            for y in range(y0,y1):
                for x in range(x0,x1-1):
                    a,b=rendered.pixelColor(x,y),rendered.pixelColor(x+1,y)
                    diff.append(abs((a.red()+a.green()+a.blue())-(b.red()+b.green()+b.blue()))/3)
            assert max(diff)>3 and sum(diff)/len(diff)>.45,(paper.width(),sum(diff)/len(diff))
            # The actual near-white frame now has a lit front plane, not a
            # solitary outline: compare top-right against lower-left strip.
            rw,rh=rendered.width(),rendered.height()
            def shade_mean(ax,ay,bx,by):
                samples=[rendered.pixelColor(x,y) for y in range(ay,by) for x in range(ax,bx)]
                return sum((c.red()+c.green()+c.blue())/3 for c in samples)/len(samples)
            bright=shade_mean(rw*3//4,2,rw-2,max(3,int(aperture.y()*sy*.55)))
            dark=shade_mean(2,rh-max(5,int(rh*.09)),rw//4,rh-3)
            assert bright-dark>12,(rw,rh,bright,dark)
            # Broad strip lighting rises toward the lower-right, as measured
            # on the physical film reference, not a darkening lower gradient.
            if y1-y0>=8:
                quarter=max(2,(y1-y0)//4)
                upper_right=shade_mean(rw*3//4,y0,rw-3,y0+quarter)
                lower_right=shade_mean(rw*3//4,y1-quarter,rw-3,y1)
                assert lower_right>upper_right+2,(rw,rh,upper_right,lower_right)
            assert seam.property("color").alphaF()<.5  # the crease lights existing tooth, not opaque paint
            # Native larger print: outer half of both long edges is pressed
            # smooth, inner half retains some relief. Vertical local pixel
            # contrast cancels the broad directional face gradient.
            if aperture.x()*sx>=11:
                margin=int(aperture.x()*sx)
                start=int((aperture.y()+aperture.height()*.12)*sy)
                end=int((aperture.y()+aperture.height()*.88)*sy)
                def local_tooth(ax,bx):
                    d=[]
                    for y in range(start,end-1):
                        for x in range(ax,bx):
                            a,b=rendered.pixelColor(x,y),rendered.pixelColor(x,y+1)
                            d.append(abs((a.red()+a.green()+a.blue())-(b.red()+b.green()+b.blue()))/3)
                    return sum(d)/len(d)
                outer=(local_tooth(3,margin//2)+local_tooth(rw-margin//2,rw-3))/2
                inner=(local_tooth(int(margin*.67),margin-2)+local_tooth(rw-margin+2,rw-int(margin*.67)))/2
                assert inner>outer+.45,(rw,margin,outer,inner)
            # Transparent scene layer above frame, photo and crease. It
            # is opt-out for the witness only, not another texture renderer.
            film=named("photoClearFilmSurface",paper);assert film and film.z()>seam.z()
            carrier=paper.parentItem()
            assert carrier.property("showClearFilm") and film.isVisible()
            if save or not getattr(tooth_witness,"filmChecked",False):
                tooth_witness.filmChecked=True
                if save:assert rendered.save(save)
                fg=film.grabToImage();QTest.qWait(70);fi=fg.image()
                assert not fi.isNull()
                alphas=[fi.pixelColor(x,y).alpha() for x in range(fi.width()) for y in range(fi.height())]
                assert 10<max(alphas)<100 and min(alphas)==0,max(alphas)
                img=named("physicalPhotoImage",paper)
                source=img.property("source").toString()
                geometry=(img.x(),img.y(),img.width(),img.height())
                carrier.setProperty("showClearFilm",False);QTest.qWait(80)
                assert not film.isVisible() and not gloss.isVisible()
                naked=paper.grabToImage();QTest.qWait(80);substrate=naked.image()
                assert not substrate.isNull() and substrate!=rendered
                if save:assert substrate.save(save+".substrate.png")
                assert source==img.property("source").toString() and geometry==(img.x(),img.y(),img.width(),img.height())
                # Only transparent-film display pixels vary. The underlying
                # verified image, aspect, data and pointer owner stay exact.
                ax=int((aperture.x()+2)*sx);bx=int((aperture.x()+aperture.width()-2)*sx)
                ay=int((aperture.y()+2)*sy);by=int((aperture.y()+aperture.height()-2)*sy)
                delta=[max(abs(a-b) for a,b in zip(rendered.pixelColor(x,y).getRgb()[:3],substrate.pixelColor(x,y).getRgb()[:3])) for x in range(ax,bx) for y in range(ay,by)]
                assert max(delta)>1 and max(delta)<65,max(delta)
                carrier.setProperty("showClearFilm",True);QTest.qWait(80)
                assert film.isVisible() and gloss.isVisible()
        top=named("photoRecessTopShadow",aperture);right=named("photoRecessRightShadow",aperture);bottom=named("photoRecessBottomShadow",aperture)
        assert top and right and bottom
        assert top.y()==0 and abs(right.x()+right.width()-aperture.width())<.01
        assert abs(bottom.y()+bottom.height()-aperture.height())<.01
        assert .5<=top.height()<=1.35 and .5<=right.width()<=1.35 and bottom.height()<top.height()*.5
        for shade in (top,right):
            g=shade.grabToImage();QTest.qWait(65);im=g.image()
            assert not im.isNull() and any(im.pixelColor(x,y).alpha()>8 for x in range(im.width()) for y in range(im.height()))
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
            tooth_witness(paper,aperture,instant,output+".gallery-tooth.png" if output and width==1080 and row_index==0 else None)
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
    if os.environ.get("CREDENZA_PHOTO_SCREENSHOT"):
        w.setWidth(1760);w.setHeight(1080);QTest.qWait(220)
        named("shelfOrdinaryEntries").setProperty("contentY",named("shelfOrdinaryEntries").property("originY"));QTest.qWait(150)
        w.grabWindow().save(os.environ["CREDENZA_PHOTO_SCREENSHOT"]+".gallery.png")
    w.setWidth(1080);w.setHeight(690);QTest.qWait(180)
    for i,expected in enumerate(all_proofs):
        click(tile(i));assert layout.property("selectedPath")==expected["path"],(i,layout.property("selectedPath"),expected["path"],tile(i).mapToScene(QPointF(tile(i).width()/2,tile(i).height()/2)))
        click(named("shelfSetOutEject"))
        # Exact production Eject handler started its real selected-file proof.
        proc=next(p for p in w.findChildren(QObject) if p.property("running") is True and p is not worker)
        pump(proc)
        live=w.property("looseProof").toVariant() if hasattr(w.property("looseProof"),"toVariant") else w.property("looseProof")
        assert live==expected
        assert w.property("issued")==i+1
        wide=expected["photo"]["width"]>expected["photo"]["height"]
        assert w.property("entryMouth")>0 and abs(w.property("entryAngle")-(90 if wide else 0))<.01
        QTest.qWait(350)
        layer=w.findChild(QObject,"photoLooseLayer")
        assert layer.property("upwardMouthY")==0 and abs(layer.property("photoTransportAngle"))<.01
        loose_item=named("mediaDeckPassiveFileCarrier")
        paper,aperture,image,lip=print_item(loose_item)
        assert image.property("source").toString().endswith(expected["photo"]["png"])
        output=os.environ.get("CREDENZA_PHOTO_SCREENSHOT")
        tooth_witness(paper,aperture,expected["photo"]["format"]=="png",output+".loose-tooth.png" if output and i==0 else None)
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
        QTest.mouseRelease(w,Qt.LeftButton,pos=center+QPoint(19,18));QTest.qWait(60)
        assert w.property("drops")==before+1 and w.property("moves")>0
        # Existing slot hover owner may flip this exact print sideways; exit
        # clears the pose without changing its receipt.
        layer.setProperty("photoMouthPreview",True);QTest.qWait(190)
        assert abs(layer.property("photoTransportAngle")-(90 if wide else 0))<.01
        layer.setProperty("photoMouthPreview",False);QTest.qWait(190)
        assert abs(layer.property("photoTransportAngle"))<.01
    # Replacing the original cannot be mistaken for the exact returned object.
    jpg.rename(home/"Cool-original.jpeg")
    Image.new("RGB",(4,4),"black").save(jpg)
    rejected=subprocess.run([sys.executable,"-B",str(repo/"scripts/media/credenza_disc_source.py"),"disc-recheck",cool["path"],cool["folder"],cool["identity"]],capture_output=True)
    assert rejected.returncode!=0
    if os.environ.get("CREDENZA_PHOTO_SCREENSHOT"):
        w.grabWindow().save(os.environ["CREDENZA_PHOTO_SCREENSHOT"])
    # Exit from this disposable fixture without any live transfer.
    w.close()
print("CREDENZA_PHOTO_NATIVE_PASS gallery actual Eject and exact backend, actual loose print, cream/cool, PNG laminate / equal JPEG, real pixel and geometry")
