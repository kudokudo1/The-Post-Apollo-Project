"""Native pointer through the exact production disc grip, portable router,
Credenza admission functions and real mouth component. Only unrelated device
owners and stock-receipt custody are synthetic; no filesystem or desktop side effects.
"""
import os,tempfile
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
owner='\n'.join(extract('CredenzaW.qml','function '+name+'(') for name in ('exactDiscTarget','offerTopVoice'))
app=QGuiApplication([])
with tempfile.TemporaryDirectory(prefix='credenza-disc-mouth-native-') as t:
    directory=Path(t)/'widgets';directory.mkdir()
    (directory.parent/'components').symlink_to(ROOT/'components',target_is_directory=True)
    (directory.parent/'assets').symlink_to(ROOT/'assets',target_is_directory=True)
    for name in ('CredenzaMediaSlotPolicy.js','MediaDeckOpticalDropGeometry.js','MediaDeckLooseDiscWheel.js','MediaDeckExactObjectLedger.js','MediaDeckSourceReturnPolicy.js','MediaDeckOpticalSourceCartridge.qml','MediaDeckCartridgeFace.qml'):
        (directory/name).symlink_to(ROOT/'widgets'/name)
    source='''import QtQuick
import "MediaDeckLooseDiscWheel.js" as DiscWheel
import "MediaDeckOpticalDropGeometry.js" as DiscGeometry
import "MediaDeckOpticalDropGeometry.js" as OpticalDropGeometry
import "CredenzaMediaSlotPolicy.js" as TopSlot
import "../components/PhysicalPhotoPrintPolicy.js" as Photo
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
    property var shelfMediaPortOwner:root
    property var trashMediaPortOwner:null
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
    function resetDisc(){topMediaPacket=null;topMediaPreview=null;layer.disc=Object.freeze({kind:"voice-o-graph",identity:"stock:voice-o-graph",diameter:discSize,caption:"TEST DISC"});token.x=18;token.y=18;}
    '''+owner+'\n'+routing+'''
    MediaDeckOpticalSourceCartridge {
        id:slot;objectName:"actualCredenzaMouth";outwardUp:true; x: 155; y: 285; width:root.mouthWidth
        packet:root.topMediaPacket;preview:!!root.topMediaPreview;seatExposureLimit:120
    }
    Item {
        id:layer;anchors.fill:parent;z:10
        property var disc:null
        property bool desktopSaveHeld:false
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
    Component.onCompleted:resetDisc()
}
'''
    (directory/'scene.qml').write_text(source)
    view=QQuickView();view.setSource(QUrl.fromLocalFile(str(directory/'scene.qml')))
    if view.status()!=QQuickView.Ready:raise RuntimeError(view.errors())
    view.show();QTest.qWait(140);root=view.rootObject()
    def pos(dx,dy):return QPoint(round(root.property('mouthX')+dx),round(root.property('mouthY')+dy))
    def get(name):return root.property(name)
    def drag(target,accept,grab=(.5,.5),via=None):
        root.resetDisc();QTest.qWait(45);d=get('discSize');start=QPoint(round(18+d*grab[0]),round(18+d*grab[1]));offset=QPoint(round(d*(grab[0]-.5)),round(d*(grab[1]-.5)));count=get('retirements')
        QTest.mousePress(view,Qt.LeftButton,Qt.NoModifier,start)
        for aim in ([via] if via is not None else [])+[target]:
            QTest.mouseMove(view,aim+offset,40);QTest.qWait(80)
        assert bool(get('topMediaPreview'))==accept,(target,accept,get('topMediaPreview'))
        QTest.mouseRelease(view,Qt.LeftButton,Qt.NoModifier,target+offset);QTest.qWait(60)
        assert get('retirements')==count+(1 if accept else 0),(target,accept,get('retirements'))
        assert bool(get('topMediaPacket'))==accept
        assert bool(get('receipt'))!=accept
    for width,diameter in ((258,195),(120,110)):
        root.setProperty('mouthWidth',width);root.setProperty('discSize',diameter);QTest.qWait(70)
        drag(pos(0,0),True)
        drag(pos(6,5),True,grab=(.28,.35))
        drag(pos(0,-diameter/2+2),True) # prior leading-edge insertion
        drag(pos(0,-diameter/4),True) # no dead band between edge and center
        drag(pos(28,0),False,via=pos(0,0)) # moving away disarms exact prior preview
        drag(pos(0,22),False,via=pos(0,0)) # below the bounded mouth
        drag(pos(0,-diameter/2-12),False)
    root.setProperty('mouthWidth',120);root.setProperty('discSize',140);QTest.qWait(60)
    drag(pos(0,0),False) # exact too-wide disc remains in original custody
    print('PASS actual native disc grip→portable router→Credenza mouth, centered/offset/edge/no-gap, compact/wide, outside and oversize refusal')
