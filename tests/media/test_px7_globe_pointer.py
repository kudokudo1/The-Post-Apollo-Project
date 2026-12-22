from pathlib import Path
from tempfile import TemporaryDirectory
import atexit
import json
import re
import sys
from PySide6.QtCore import QUrl,QPoint,Qt,qInstallMessageHandler
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest
app=QGuiApplication([])
msgs=[]
qInstallMessageHandler(lambda m,c,s:msgs.append(s))
repo=Path(__file__).resolve().parents[2]
source=(repo/"widgets/MediaDeckW.qml").read_text()
a=source.index("                MouseArea {\n                    id: domeTrackball")
b=source.index("                // Opening the lid",a)
handler=source[a:b]
binding=re.search(r"readonly property bool recorderOrbFeature: (.+)",source).group(1)
assert 'Quickshell.env("POST_APOLLO_PX7_ORB_PREVIEW")' in binding
binding=binding.replace('Quickshell.env("POST_APOLLO_PX7_ORB_PREVIEW")','witness.previewValue')
legacy="--legacy" in sys.argv
scratch=TemporaryDirectory(prefix="px7-globe-witness-")
atexit.register(scratch.cleanup)
f=Path(scratch.name)/"globe.qml"
f.write_text("""import QtQuick
import "file://REPO/widgets" as Deck
import "file://REPO/widgets/MediaDeckPx7OrbGeometry.js" as Px7Orb
import "file://REPO/components/Px7DomeTrackball.js" as DomeTrackball
Rectangle { id: witness; color:"#100b13"; width:540; height:330
    property alias pose: takeMenu.orbRotation
    readonly property real discDepth: sphere.front.depth
    readonly property real tapeDepth: sphere.reverse.depth
    readonly property bool isBack: deck.px7TapeRackView
    property int clicks: 0
    property string previewValue: PREVIEW_VALUE
    readonly property bool orbEnabled: PRODUCTION_BINDING
    property int legacyRollSteps: 0
    QtObject {
        id:deck
        property bool px7TapeRackView:false
        property bool px7TopEmpty:true
        property var px7TopSeat:null
    }
    QtObject {
        id:takeMenu
        property bool orbPreviewEnabled:witness.orbEnabled
        property string orbRestFace:"disc"
        property bool orbMicMode:orbRestFace==="mic"
        property bool orbSettingsMode:orbMicMode || orbRestFace==="output"
        property string orbMediaFace:deck.px7TapeRackView ? "tape" : "disc"
        function rollSurface(previous, now) { ++witness.legacyRollSteps; }
        function settleSurface() {}
        function targetOrbFace(face) {
            orbRestFace=face;
            if (!orbSettingsMode) deck.px7TapeRackView=face==="tape";
            orbRotation=Px7Orb.faceHome(face);
        }
        property bool lidRaised:false
        property bool glassSettled:true
        property bool closeStackPending:false
        property bool tapeRackTurning:false
        property bool orbShowing:false
        property var orbRotation:Px7Orb.identity()
        property var orbReturnFrom:Px7Orb.identity()
        property var orbReturnTo:Px7Orb.identity()
        function beginSurfaceGrab() {}
        function tapeReelBusy() { return false; }
    }
    QtObject {
        id:orbReturn
        property bool running:false

    }
    QtObject { id:sideRecorderCapture; property bool busy:false; property bool recording:false
        property bool capturedVoiceOGraphBlank:false }
    QtObject { id:takeReel; property real wellRadius:116 }
    Item {
        id:hingedCover
        anchors.centerIn:parent
        width:289;height:289
        Deck.MediaDeckPx7MediaGlobe {
            id:sphere
            anchors.fill:parent
            apertureRadius:takeReel.wellRadius;orientation:takeMenu.orbRotation
            disc: ({diameter:147,artwork:"file://REPO/assets/media/wav-apollo-disc.svg"})
            backingDiscs: [
                {diameter:189,artwork:"file://REPO/assets/media/data-cdr-blank.svg"},
                {diameter:147,artwork:"file://REPO/assets/media/wav-apollo-disc.svg"}
            ]
            cassette: ({id:"sample",folder:"/foo",label:"Cassette Test",palette:"apollo",scale:1})
        }
        Rectangle { id:tapeTrackList; x:68;y:161; width:150;height:20; visible:deck.px7TapeRackView
            property int count:1; color:"transparent"
            MouseArea { anchors.fill:parent; onClicked:++witness.clicks }
        }
        Item { id:tapeRack; property var sideSpines:[] }
        Item { id:tapeSpineRow; visible:false }
        Item { id:prepareLibraryCassette; visible:false }
        QtObject { id:domeGestures; function radial(at) {return Math.hypot(at.x-144.5,at.y-144.5)} }
        HANDLER
    }
}""".replace("REPO",str(repo)).replace("HANDLER",handler).replace("PRODUCTION_BINDING",binding).replace("PREVIEW_VALUE",json.dumps("0" if legacy else "")))
v=QQuickView()
v.setSource(QUrl.fromLocalFile(str(f)))
assert not v.errors(),v.errors()
v.show();QTest.qWait(150)
root=v.rootObject()
assert root.property("orbEnabled") is not legacy
if legacy:
    QTest.mousePress(v,Qt.LeftButton,Qt.NoModifier,QPoint(165,118))
    QTest.mouseMove(v,QPoint(241,118),12)
    QTest.mouseRelease(v,Qt.LeftButton,Qt.NoModifier,QPoint(241,118))
    assert root.property("legacyRollSteps")>0
    assert root.property("discDepth")==1
    print("Explicit 0 preserves the old reel pointer path.")
    sys.exit(0)
# Drag across the entire projected circle, with the native front owner.
QTest.mousePress(v,Qt.LeftButton,Qt.NoModifier,QPoint(165,118))
for x in range(169,374,8):
    QTest.mouseMove(v,QPoint(x,118),3)
assert root.property("tapeDepth")>.98,root.property("tapeDepth")
QTest.mouseRelease(v,Qt.LeftButton,Qt.NoModifier,QPoint(373,118))
assert root.property("isBack")
# Click an actual tape-list hit: the higher-z trackball must pass through.
QTest.mouseClick(v,Qt.LeftButton,Qt.NoModifier,QPoint(260,187))
assert root.property("clicks")==1,root.property("clicks")
# This point is inside the old rejected center lane and outside the list.
QTest.mousePress(v,Qt.LeftButton,Qt.NoModifier,QPoint(213,110))
values=[]
for x in range(221,423,8):
    QTest.mouseMove(v,QPoint(x,110),3)
    values.append(root.property("discDepth"))
    if x%48==29:
        frame=v.grabWindow()
        outside=[]
        for y in range(frame.height()):
            for j in range(frame.width()):
                if (j+.5-270)**2+(y+.5-165)**2 <= 117.5**2: continue
                rgb=frame.pixelColor(j,y)
                # One pixel of software antialiasing at the hard aperture
                # and one channel step of Canvas rounding aren't leaked art.
                if max(abs(rgb.red()-16),abs(rgb.green()-11),abs(rgb.blue()-19))>1:
                    outside.append((j,y))
        assert not outside,outside[:8]
assert max(values)>.98 and min(values)<-.9,values
QTest.mouseRelease(v,Qt.LeftButton,Qt.NoModifier,QPoint(421,110))
assert not root.property("isBack")
errors=[m for m in msgs if any(x in m for x in ("TypeError","ReferenceError","Unable to assign","not available"))]
assert not errors,errors
print("Exact QML trackball: continuous front and reverse holds, rack click preserved, painted frames clipped to the fixed circle.")
