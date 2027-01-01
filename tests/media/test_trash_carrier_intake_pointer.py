"""Native pointer through the exact production disc grip, portable router,
Credenza admission functions and real mouth component. Only unrelated device
owners and stock-receipt custody are synthetic; no filesystem or desktop side effects.
"""
import os,tempfile,json,subprocess
from pathlib import Path
os.environ.setdefault('QT_QPA_PLATFORM','offscreen')
os.environ.setdefault('QT_QUICK_BACKEND','software')
from PySide6.QtCore import QPoint,Qt,QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest
ROOT=Path(__file__).resolve().parents[2]
def extract(filename,needle):
    text=(ROOT/'widgets'/filename).read_text();start=text.index(needle)
    openbrace=text.index('{',start);level=1;end=openbrace+1
    while level:
        level+=(text[end]=='{')-(text[end]=='}');end+=1
    return text[start:end]
mechanic=extract('MediaDeckEjectedTakeDisc.qml','MouseArea {\n            id: discGrip')
routing=extract('MediaDeckW.qml','function sharedPortableDiscDrop(')
owner=''
app=QGuiApplication([])
with tempfile.TemporaryDirectory(prefix='credenza-disc-mouth-native-') as t:
    directory=Path(t)/'widgets';directory.mkdir()
    (directory.parent/'components').symlink_to(ROOT/'components',target_is_directory=True)
    (directory.parent/'assets').symlink_to(ROOT/'assets',target_is_directory=True)
    for name in ('CredenzaMediaSlotPolicy.js','MediaDeckOpticalDropGeometry.js','MediaDeckLooseDiscWheel.js','MediaDeckSourceReturnPolicy.js','MediaDeckOpticalSourceCartridge.qml','MediaDeckCartridgeFace.qml','TrashCarrierIntake.qml'):
        (directory/name).symlink_to(ROOT/'widgets'/name)
    original=Path(t)/'original.txt';original.write_text('original retained')
    stat=original.stat()
    identity=f'{stat.st_dev}:{stat.st_ino}:{stat.st_size}:{stat.st_mtime_ns}:{stat.st_ctime_ns}'
    proof=json.loads(subprocess.check_output(['python','-B',str(ROOT/'scripts/media/credenza_disc_source.py'),'disc-recheck',str(original),str(original.parent),identity]))
    source='''import QtQuick
import "MediaDeckLooseDiscWheel.js" as DiscWheel
import "MediaDeckOpticalDropGeometry.js" as DiscGeometry
import "MediaDeckOpticalDropGeometry.js" as OpticalDropGeometry
import "CredenzaMediaSlotPolicy.js" as TopSlot
import "MediaDeckSourceReturnPolicy.js" as SourceReturn
Item {
    id: root
    width:560;height:500
    property var screen: output
    QtObject { id: output; property int width:root.width; property int height:root.height }
    property real mouthWidth:258
    property real discSize:195
    property bool soulPickerActive:false
    property var topMediaPacket:null
    property var topMediaPreview:null
    property var pendingCd:null
    property var pendingTape:null
    property var pendingDisc:null
    property var pendingCassetteIssue:null
    property var pendingFileOutlet:null
    property string topMediaFeedback:""
    property int retirements:0
    property alias receipt:layer.disc
    property var shelfMediaPortOwner:null
    property var trashMediaPortOwner:root
    readonly property var topPort:({visible:slot.visible,point:slot.mouthCenter,aperture:slot.openingWidth,screen:output})
    readonly property real mouthX:slot.mouthCenter.x
    readonly property real mouthY:slot.mouthCenter.y
    property var px7LowerDiscHover:null
    property var px7TopLanding:null
    property var px7TopHover:null
    property var opticalTransferOrigin:null
    property var px7PlaylistHover:null
    property var px7VoiceRecordedDisc:null
    property var px7OggRecordedDisc:null
    function px7EncodedReceiptAllowed(disc) {return false}
    function offerOpticalCartridgeCd(...args) {return false}
    function px7PlaylistDrop(...args) {return false}
    function offerPx7LowerDisc(...args) {return false}
    function px7TopPoint(){return null}
    function updateOpticalDiscHover(...args){}
    function resetOpticalDiscPreview(){}
    function cancelPx7TopPreview(){}
    property string proofText
    property int count:intake.entries.length
    property bool pending:!!intake.pending
    property bool armed:!!intake.preview
    property bool canEject:true
    property var originalMedia:null
    function resetDisc(){layer.disc=Object.freeze({kind:"shelf-file",shelfFile:JSON.parse(proofText),diameter:discSize,caption:"TEST DISC"});token.x=18;token.y=18;}
    function offerTopDisc(source,object,pose,release){return intake.offerDisc(source,object,pose,release)}
    function finish(text){return intake.complete(intake.pending,JSON.parse(text))}
    function returnFirst(){return intake.requestReturn(intake.entries[0])}
    function ejectFirst(){return intake.eject(intake.entries[0])}
    function returnTrashCarrier(packet,port,pos){if(!canEject || !intake.owns(packet) || layer.disc)return false;layer.disc=packet.media;return true}
    TrashCarrierIntake{id:intake;available:true;port:root.topPort;mediaDeck:root;verify:request=>true}
    '''+owner+'\n'+routing+'''
    MediaDeckOpticalSourceCartridge {
        id:slot;objectName:"actualCredenzaMouth";outwardUp:true; x: 155; y: 285; width:root.mouthWidth
        preview:root.armed||root.pending;seatExposureLimit:120
    }
    Item {
        id:layer;anchors.fill:parent;z:10
        property var disc:null
        property bool desktopSaveHeld:false
        property bool receiving:false
        property bool sourceReturnPending:false
        property bool pilePickable:true
        property bool inDiscTransfer:false
        property bool sourceReturnRequired:false
        property real upwardMouthY:0
        property real downwardMouthY:0
        property bool directRecorderEject:false
        property bool desktopSaveIdle:true
        property real looseFaceAngle:0
        property string ejectPile:""
        property point discGrabOffset
        property Item contentItem:root
        property var parkedOutput:output
        readonly property rect parkedRect:Qt.rect(token.x,token.y,token.width,token.height)
        function retireExact(exact){if(exact!==disc)return false;disc=null;root.retirements++;return true}
        function sourceReturnRequested(exact){}
        function discMoved(exact,point){root.sharedPortableDiscDrop(layer,exact,point,false)}
        function discReleased(exact,point){root.sharedPortableDiscDrop(layer,exact,point,true)}
        Timer{id:discFall} Timer{id:discSlide} Timer{id:edgeMouthReveal}
        Item {id:token;objectName:"actualDiscPose";x:18;y:18;width:root.discSize;height:width;visible:!!layer.disc
            Rectangle {anchors.fill:parent;radius:width/2;color:"#a879ed"}
            '''+mechanic+'''
        }
    }

}
'''
    (directory/'scene.qml').write_text(source)
    view=QQuickView();view.setSource(QUrl.fromLocalFile(str(directory/'scene.qml')))
    if view.status()!=QQuickView.Ready:raise RuntimeError(view.errors())
    view.show();QTest.qWait(140);root=view.rootObject()
    def pos(dx,dy):return QPoint(round(root.property('mouthX')+dx),round(root.property('mouthY')+dy))
    def get(name):return root.property(name)
    root.setProperty('proofText',json.dumps(proof))
    def drag(dx=0,dy=0):
        root.resetDisc();QTest.qWait(45);d=get('discSize');start=QPoint(round(18+d*.5),round(18+d*.5));aim=pos(dx,dy)
        QTest.mousePress(view,Qt.LeftButton,Qt.NoModifier,start)
        QTest.mouseMove(view,aim,40);QTest.qWait(80)
        armed=get('armed')
        QTest.mouseRelease(view,Qt.LeftButton,Qt.NoModifier,aim);QTest.qWait(60)
        return armed
    assert drag() and get('pending') and get('count')==0 and get('retirements')==0
    assert root.finish(json.dumps(proof)) and get('count')==1 and get('retirements')==1 and not get('receipt')
    assert root.ejectFirst() and get('receipt') and get('count')==0
    assert drag() and root.finish(json.dumps(proof))
    assert not drag() and not get('pending') and get('count')==1
    # exact duplicate loose token is artificial; clear it before further pickup
    assert root.returnFirst() and not root.finish('{}') and get('count')==1
    assert root.returnFirst() and root.finish(json.dumps(proof)) and get('count')==0
    assert not drag(50,0) and not get('pending')
    assert original.read_text()=='original retained' and original.stat().st_ino==stat.st_ino
    root.setProperty('mouthWidth',120);root.setProperty('discSize',110);QTest.qWait(50)
    assert drag(0,0) and root.finish(json.dumps(proof)) and get('count')==1
    print('PASS native actual disc grip and portable router -> Trash mouth; exact transfer, duplicate refusal, eject, stale return, unmodified original, compact/wide')
