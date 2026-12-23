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
target=source[source.index("                function targetOrbFace("):source.index("                readonly property bool orbInputReady:")]
settle=source[source.index("                NumberAnimation {\n                    id: orbReturn"):source.index("                property var surfacePose: DomeTrackball.home()")]
cap_actions=source[source.index("                function returnToOrbMediaFace("):source.index("                readonly property string miniStock:")]
cap_owner=source[source.index("    component RecorderLidCapPointer:"):source.index("    component DeckSidePanelFace:")]
cap_mount=source[source.index("                RecorderLidCapPointer {\n                    id: menuHub"):source.index("                RecorderLidCapPointer {\n                    id: mirrorLatch")]
cap_phase=source[source.index("            property real hubFaceOffset:"):source.index("            onHubFaceOffsetChanged:")]
cap_globe=re.search(r"capPressPhase: (.+)",source).group(1)
voice="--voice" in sys.argv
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
    CAP_OWNER
    property alias pose: takeMenu.orbRotation
    readonly property real capDepth: sphere.capFaceDepth
    readonly property real hubPhase: reelHubFeedback.hubTravelPhase
    readonly property bool hubHeld: menuHub.pressed
    readonly property bool visibleSphere: sphere.visible
    readonly property real discDepth: sphere.front.depth
    readonly property real tapeDepth: sphere.reverse.depth
    readonly property bool isBack: deck.px7TapeRackView
    property int clicks: 0
    property int closeCount: 0
    readonly property bool lidOpen: takeMenu.lidRaised
    readonly property string settledFace: takeMenu.orbRestFace
    readonly property var retainedPose: deck.px7OrbSession.rotation
    // The real owner survives destruction of the temporary stack Item.
    // Reset the witness to the same entry bindings used for each new Loader.
    function reopenStack() {
        takeMenu.orbRotation=deck.px7OrbSession.rotation.slice();
        takeMenu.orbRestFace=deck.px7OrbSession.face;
        takeMenu.orbTargetFace=deck.px7OrbSession.face;
        takeMenu.closeStackPending=false;
    }
    function tapeHitY() {
        const hit=sphere.cassetteDropTarget;
        return hit ? hit.mapToItem(witness,hit.width/2,hit.height/2).y : -1;
    }
    property string previewValue: PREVIEW_VALUE
    readonly property bool orbEnabled: PRODUCTION_BINDING
    property int legacyRollSteps: 0
    QtObject {
        id:deck
        readonly property Item contentItem:witness
        property bool px7TapeRackView:false
        property var px7OrbSession:Px7Orb.initialRestState()
        property bool px7TopEmpty:true
        property var px7TopSeat:null
    }
    Item {
        id:takeMenu
        width:289
        readonly property bool orbInMotion:orbReturn.running || domeTrackball.rolling
        readonly property bool insideGlassFacesViewer:false
        readonly property point surfaceProjection: Qt.point(0,0)
        readonly property real carrierProjection:1
        CAP_ACTIONS
        property bool orbPreviewEnabled:witness.orbEnabled
        property string orbRestFace:deck.px7OrbSession.face
        property bool orbMicMode:orbRestFace==="mic"
        property bool orbSettingsMode:orbMicMode || orbRestFace==="output"
        property string orbMediaFace:orbPreviewEnabled ? deck.px7OrbSession.mediaFace : deck.px7TapeRackView ? "tape" : "disc"
        function rollSurface(previous, now) { ++witness.legacyRollSteps; }
        function settleSurface() {}
        TARGET
        property string orbTargetFace:deck.px7OrbSession.face
        property bool liftAfterOrbInput:false
        readonly property var orbDisplayedRotation: orbReturn.running
            ? Px7Orb.interpolate(orbReturnFrom,orbReturnTo,orbReturnProgress) : orbRotation
        property real orbReturnProgress:1
        property bool lidRaised:false
        property bool glassSettled:true
        property bool closeStackPending:false
        property bool tapeRackTurning:false
        readonly property bool orbShowing: orbPreviewEnabled && !lidRaised && glassSettled
        property var orbRotation:deck.px7OrbSession.rotation.slice()
        property var orbReturnFrom:Px7Orb.identity()
        property var orbReturnTo:Px7Orb.identity()
        function beginSurfaceGrab() {}
        function tapeReelBusy() { return false; }
    }
    SETTLE
    QtObject { id:sideRecorderCapture; property bool busy:false; property bool recording:false
        property bool capturedVoiceOGraphBlank:false }
    QtObject { id:takeReel; property real wellRadius:116; property bool presentationBusy:false
        function lowerStack() { ++witness.closeCount; takeMenu.closeStackPending=false; }
        HUB_OFFSET
    }
    QtObject { id:lensCoast; function stop() {} }
    QtObject { id:reelHubLight; property bool available:true }
    Item {
        id:reelHubFeedback
        width:289
        readonly property bool hubDown:menuHub.pressed
        HUB_PHASE
    }
    Item {
        id:hingedCover
        anchors.centerIn:parent
        width:289;height:289
        Deck.MediaDeckPx7MediaGlobe {
            id:sphere
            anchors.fill:parent
            visible: takeMenu.orbShowing
            cassetteTargetReady: deck.px7TapeRackView
            apertureRadius:takeReel.wellRadius;orientation:takeMenu.orbDisplayedRotation
            capPressPhase: CAP_GLOBE
            disc: ({diameter: TOP_DIAMETER,artwork:"file://REPO/assets/media/TOP_ART"})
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
        CAP_MOUNT
    }
}""".replace("REPO",str(repo))
    .replace("CAP_OWNER",cap_owner).replace("CAP_MOUNT",cap_mount).replace("CAP_GLOBE",cap_globe)
    .replace("HUB_OFFSET",source[source.index("            function reelHubFaceOffset("):source.index("            function clipReelHubWell(")])
    .replace("HUB_PHASE",cap_phase).replace("TOP_DIAMETER","214" if voice else "147")
    .replace("TOP_ART","voice-o-graph-blank.svg" if voice else "wav-apollo-disc.svg").replace("HANDLER",handler).replace("TARGET",target).replace("CAP_ACTIONS",cap_actions).replace("SETTLE",settle).replace("PRODUCTION_BINDING",binding).replace("PREVIEW_VALUE",json.dumps("0" if legacy else "")))
v=QQuickView()
v.setSource(QUrl.fromLocalFile(str(f)))
assert not v.errors(),v.errors()
v.show();QTest.qWait(150)
root=v.rootObject()
def wait_for_face(back):
    for _ in range(35):
        if root.property("isBack") == back and root.property("visibleSphere"):
            return
        QTest.qWait(25)
    assert root.property("isBack") == back and root.property("visibleSphere")
assert root.property("orbEnabled") is not legacy
if legacy:
    QTest.mousePress(v,Qt.LeftButton,Qt.NoModifier,QPoint(165,118))
    QTest.mouseMove(v,QPoint(241,118),12)
    QTest.mouseRelease(v,Qt.LeftButton,Qt.NoModifier,QPoint(241,118))
    assert root.property("legacyRollSteps")>0
    assert root.property("discDepth")==1
    print("Explicit 0 preserves the old reel pointer path.")
    sys.exit(0)
center=QPoint(270,165)
restframe=v.grabWindow()
rest=root.property("capDepth")
QTest.mousePress(v,Qt.LeftButton,Qt.NoModifier,center)
assert root.property("hubHeld")
QTest.qWait(35)
assert rest-.17 < root.property("capDepth") < rest
QTest.qWait(110)
assert abs(root.property("capDepth")-(rest-.17))<.002
pressed=v.grabWindow()
assert restframe.pixelColor(298,165)!=pressed.pixelColor(298,165)
assert restframe.pixelColor(325,150)==pressed.pixelColor(325,150)
QTest.mouseRelease(v,Qt.LeftButton,Qt.NoModifier,center)
assert not root.property("hubHeld")
QTest.qWait(230)
assert abs(root.property("capDepth")-rest)<.002
assert v.grabWindow().pixelColor(298,165)==restframe.pixelColor(298,165)
# A corner of the square hit bounds is not part of the round cap.
QTest.mousePress(v,Qt.LeftButton,Qt.NoModifier,QPoint(233,128))
assert not root.property("hubHeld")
QTest.mouseRelease(v,Qt.LeftButton,Qt.NoModifier,QPoint(233,128))
# The globe paints front at rest and begins the next drag without
# rewriting an already upside-down pose.
assert root.property("visibleSphere")
root.setProperty("pose",[0.0,0.0,0.0,1.0])
QTest.mousePress(v,Qt.LeftButton,Qt.NoModifier,QPoint(165,118))
assert abs(root.property("pose")[3])>.999
QTest.mouseRelease(v,Qt.LeftButton,Qt.NoModifier,QPoint(165,118))
QTest.qWait(20)
assert abs(root.property("pose")[3])>.999
root.setProperty("pose",[1.0,0.0,0.0,0.0])
# A rim-following quarter circle uses this same left-button MouseArea.
# It must show the in-plane motion while held, then commit the closest
# rolled Disc detent. Reverse the sweep before the existing across drag.
import math
def pose_components():
    value=root.property("pose")
    return list(value.toVariant() if hasattr(value,"toVariant") else value)
for start,end in [(0,90),(90,0)]:
    direction=1 if end>start else -1
    def rim(degree):
        angle=math.radians(degree)
        return QPoint(270+round(98*math.cos(angle)),165+round(98*math.sin(angle)))
    QTest.mousePress(v,Qt.LeftButton,Qt.NoModifier,rim(start))
    for degree in range(start+3*direction,end+direction,3*direction):
        QTest.mouseMove(v,rim(degree),3)
        assert root.property("discDepth")>.985,root.property("discDepth")
    if end==90:
        assert abs(pose_components()[3])>.60,pose_components()
    QTest.mouseRelease(v,Qt.LeftButton,Qt.NoModifier,rim(end))
    QTest.qWait(260)
    assert root.property("settledFace")=="disc"
    if end==90:
        assert abs(abs(pose_components()[3])-math.sqrt(.5))<.001,pose_components()
    else:
        assert abs(pose_components()[0])>.999,pose_components()
# Drag across the entire projected circle, with the native front owner.
QTest.mousePress(v,Qt.LeftButton,Qt.NoModifier,QPoint(165,118))
for x in range(169,374,8):
    QTest.mouseMove(v,QPoint(x,118),3)
assert root.property("tapeDepth")>.98,root.property("tapeDepth")
QTest.mouseRelease(v,Qt.LeftButton,Qt.NoModifier,QPoint(373,118))
wait_for_face(True)
flip_center=root.tapeHitY()
def quaternion(value):
    # Qt exposes JavaScript arrays as QJSValue or QVariantList depending on
    # how the property was assigned. Compare the four numeric components,
    # not the identity of two distinct wrapper objects.
    return list(value.toVariant() if hasattr(value,"toVariant") else value)
def same_rotation(left,right):
    a,b=quaternion(left),quaternion(right)
    assert len(a)==len(b)==4,(a,b)
    assert abs(sum(x*y for x,y in zip(a,b)))>0.999999,(a,b)
rolled=quaternion(root.property("pose"))
assert root.property("settledFace")=="tape"
same_rotation(root.property("retainedPose"),rolled)
for cycle in range(2):
    QTest.mouseClick(v,Qt.MiddleButton,Qt.NoModifier,center)
    assert root.property("lidOpen")
    same_rotation(root.property("pose"),rolled)
    QTest.mouseClick(v,Qt.MiddleButton,Qt.NoModifier,center)
    assert not root.property("lidOpen")
    same_rotation(root.property("pose"),rolled)
    before=root.property("closeCount")
    QTest.mouseClick(v,Qt.LeftButton,Qt.NoModifier,center)
    assert root.property("closeCount")==before+1
    root.reopenStack()
    assert root.property("settledFace")=="tape"
    same_rotation(root.property("pose"),rolled)
root.setProperty("pose",[0.0,1.0,0.0,0.0])
QTest.qWait(32)
normal_center=root.tapeHitY()
assert 120 < normal_center < 162 and abs(normal_center-flip_center)>35,(normal_center,flip_center)
root.setProperty("pose",rolled)
# Click an actual tape-list hit: the higher-z trackball must pass through.
QTest.mouseClick(v,Qt.LeftButton,Qt.NoModifier,QPoint(222,187))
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
wait_for_face(False)
errors=[m for m in msgs if any(x in m for x in ("TypeError","ReferenceError","Unable to assign","not available"))]
assert not errors,errors
print("Exact QML trackball: continuous front and reverse holds, rack click preserved, painted frames clipped to the fixed circle.")
