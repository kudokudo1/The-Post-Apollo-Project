pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "MediaDeckTypedCordPolicy.js" as TypedPolicy

// One passive portable storage body, with either exact observed or unassigned backing.
// A typed visual claim does NOT publish a data pair or grant file access.
PanelWindow {
    id: window
    required property var unit
    property var registry: null
    property bool workingMode: false
    readonly property string headId: (unit.observedDevice ? "observed-usb-storage:" : "spawned-usb-storage:")+unit.deviceId
    property string socketKey: ""
    property var claimBank: null
    property var rearBank: null
    readonly property string rearKey: headId+":rear"
    readonly property point rearPoint: Qt.point(paintFront.x+steering.normal(drawAngle).x*length,
        paintFront.y+steering.normal(drawAngle).y*length)
    readonly property var rearPort: registry ? ({key:rearKey,kind:"usb-c",seat:rearPoint,angle:drawAngle,
        visible:!!unit.presentKnown && visible,sessionOnly:true,visualOnly:true,accepting:!!unit.presentKnown}) : null
    function retireRear() {
        const old=rearBank;
        old?.retirePortableVisualSocket(rearKey,rearPoint,drawAngle);
    }
    readonly property bool hasClaim: !!socketKey && claimBank?.claims?.[socketKey]===headId
    readonly property var fitted: hasClaim ? TypedPolicy.admitted(claimBank.rows,claimBank.claims,socketKey,"usb-c",headId) : null
    readonly property bool extended: unit.noseExtended
    screen: unit.output
    visible: !!unit.output && (grip.active || !hasClaim || !!fitted)
    anchors { top:true; bottom:true; left:true; right:true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"; focusable: false
    property QtObject looseLayerState: MediaDeckPortableLayerState {
        eligible: !window.hasClaim
        workingMode: window.workingMode
        grabActive: grip.active
        fallbackTier: "overlay"
        raiseOnAcquire: false
    }
    WlrLayershell.layer: looseLayerState.layer === "bottom" ? WlrLayer.Bottom : WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    readonly property Item deviceGrip: pointer
    readonly property string mountCaption: !unit.observedDevice ? "UNASSIGNED" : !unit.presentKnown ? "PRESENCE UNKNOWN" : unit.mountState === "mounted" ? "MOUNTED"
        : unit.mountState === "unmounted" ? "NOT MOUNTED" : "MOUNT UNKNOWN"
    readonly property real span: 33
    readonly property real length: 62
    readonly property real handDepth: length/2
    readonly property real restAngle: fitted?.angle ?? unit.angle
    readonly property point restTip: fitted?.seat ?? grip.constrainFreeTip(unit.tip ?? Qt.point(unit.position.x+span/2,unit.position.y+length),restAngle)
    readonly property real drawAngle: grip.active ? grip.angle : restAngle
    readonly property point drawTip: grip.active ? grip.tip : restTip
    readonly property bool seatedPaint: !grip.active && !!fitted
    readonly property point paintFront: seatedPaint
        ? Qt.point(drawTip.x-steering.normal(drawAngle).x*10,drawTip.y-steering.normal(drawAngle).y*10) : drawTip
    readonly property rect headBounds: grip.bounds(paintFront,drawAngle,span,length)
    readonly property var frame: ({front:paintFront, angle:drawAngle-180, span, length, pivot:length, scale:1, seated:seatedPaint})
    readonly property point frozenTip: grip.context?.tip ?? paintFront
    readonly property real frozenAngle: grip.context?.angle ?? drawAngle
    readonly property rect hitBounds: grip.bounds(frozenTip,frozenAngle,span,length)
    function remember(tip,angle) {
        const box=grip.bounds(tip,angle,span,length);
        unit.tip=tip; unit.angle=angle; unit.position=Qt.point(box.x,box.y);
    }
    onFittedChanged: if (fitted && !grip.active) remember(fitted.seat,fitted.angle)
    function releaseClaim() {
        const old=claimBank;
        if (old?.activeHead===headId) old.activeHead="";
        old?.release(headId);
        socketKey=""; claimBank=null;
    }
    onRegistryChanged: {
        if (claimBank && claimBank!==registry) releaseClaim();
        if (rearBank && rearBank!==registry) retireRear();
        rearBank=registry;
    }
    Component.onCompleted: rearBank=registry
    Connections {
        target:window.unit
        function onPresentKnownChanged() { if (!window.unit.presentKnown) { window.retireRear(); window.releaseClaim(); } }
    }
    Component.onDestruction: { retireRear(); releaseClaim(); }
    function toggleNose() {
        if (!hasClaim && !grip.active) unit.noseExtended=!unit.noseExtended;
    }
    MediaDeckVisualPatchRegistry { id: steering }
    MediaDeckCordGrip {
        id: grip
        outputClip: Qt.rect(2,2,Math.max(0,window.width-4),Math.max(0,window.height-4))
        sleeveSpan:window.span; sleeveLength:window.length
    }
    function pointerInside(p) { return p && p.x>=0 && p.y>=0 && p.x<width && p.y<height; }
    mask: Region {
        x:Math.floor(pointer.x); y:Math.floor(pointer.y)
        width:pointer.visible?Math.ceil(pointer.width):0; height:pointer.visible?Math.ceil(pointer.height):0
    }
    MediaDeckJackPullArea {
        id: pointer
        objectName:"apolloSongObservedUsbStorageGrip"
        x: window.hitBounds.x; y:window.hitBounds.y; width:window.hitBounds.width; height:window.hitBounds.height
        pointerSpace:window.contentItem
        pickerAvailable:false
        cordMiddleAvailable: !window.hasClaim && !grip.active
        pickupAllowed: !window.registry?.activeHead || window.registry.activeHead===window.headId
        property point offset
        property point latestRaw
        property point freeDropTip
        property real freeDropAngle:180
        property bool moved:false
        property var capturedBank:null
        Accessible.name: "USB storage. "+window.mountCaption+". Drag to move; click or middle click to retract or extend visual plug."
        onPullArmed: {
            moved=false;
            const tip=window.restTip;
            if(!grip.begin({key:window.headId,screen:window.screen,origin:pullOrigin,tip,angle:window.restAngle},steering)) return;
            const axis=steering.normal(window.restAngle);
            offset=Qt.point(tip.x+axis.x*window.handDepth-pullOrigin.x,tip.y+axis.y*window.handDepth-pullOrigin.y);
            capturedBank=window.registry;
            if(capturedBank) capturedBank.activeHead=window.headId;
        }
        onPullMoved: delta=>{
            if(!grip.active) return;
            moved=true;
            const raw=Qt.point(pullOrigin.x+delta.x,pullOrigin.y+delta.y);
            const center=Qt.point(raw.x+offset.x,raw.y+offset.y);
            const state=grip.sample(delta,center,{depth:window.handDepth,canFit:false});
            if(!state) return;
            latestRaw=raw;
            freeDropAngle=state.angle;
            freeDropTip=grip.constrainFreeTip(steering.tipForNeck(center,state.angle,window.handDepth),state.angle);
            const mayFit=!!capturedBank && window.unit.presentKnown && window.extended && window.looseLayerState.allowsNewConnection
                && capturedBank===window.registry && window.pointerInside(raw);
            const approach=mayFit?TypedPolicy.nearest(capturedBank.rows,capturedBank.claims,state.contact,"usb-c",window.headId,26):null;
            const direct=mayFit?TypedPolicy.nearest(capturedBank.rows,capturedBank.claims,state.contact,"usb-c",window.headId,13):null;
            grip.aim({point:center,depth:window.handDepth,angle:approach?.angle ?? state.angle,
                seatTip:direct?.seat ?? null,candidate:direct?{id:direct.key,angle:direct.angle}:null});
        }
        onPullEnded: (position,dropped)=>{
            const canAttach=window.looseLayerState.allowsNewConnection && window.unit.presentKnown && window.extended;
            const bank=capturedBank;
            const pose=grip.finishOnOutput(window.headId,window.screen,dropped,position);
            if (bank?.activeHead===window.headId) bank.activeHead="";
            capturedBank=null;
            if (!pose) return;
            const close=latestRaw && Math.hypot(position.x-latestRaw.x,position.y-latestRaw.y)<=8;
            const exact=canAttach && pose.insideOutput && close && bank===window.registry ? pose.candidate?.id ?? "" : "";
            if (window.claimBank && window.claimBank!==bank) window.releaseClaim();
            const result=bank?.commit(exact,"usb-c",window.headId) ?? "";
            window.socketKey=result; window.claimBank=result?bank:null;
            if (result && window.fitted) window.remember(window.fitted.seat,window.fitted.angle);
            else if (pose.candidate && freeDropTip) window.remember(freeDropTip,freeDropAngle);
            else window.remember(pose.tip,pose.angle);
        }
        onClicked: mouse=>{ if(mouse.button===Qt.LeftButton && !moved) window.toggleNose(); }
        onCordMiddleClicked:window.toggleNose()
        MediaDeckApolloSongHead {
            frame:window.frame
            localOrigin:Qt.point(pointer.x,pointer.y)
            pinSeated:window.seatedPaint; gripPressed:pointer.pressed; gripHovered:pointer.containsMouse
            sourceComponent:MediaDeckUsbCStorageArt {
                extended:window.extended; contacting:window.seatedPaint
                held:pointer.pressed; hovered:pointer.containsMouse
                rearReceptacle:true
            }
        }
    }
    // Caption remains readable, separate from rotated object geometry and hit.
    Text { x:window.headBounds.x+window.headBounds.width/2-width/2; y:window.headBounds.y+window.headBounds.height+2
        text:"USB STORAGE"; color:"#dcf3fa"; font.pixelSize:10; style:Text.Outline; styleColor:"#1c122e" }
    Text { x:window.headBounds.x+window.headBounds.width/2-width/2; y:window.headBounds.y+window.headBounds.height+15
        text:window.mountCaption; color:"#dcf3fa"; font.pixelSize:9; style:Text.Outline; styleColor:"#1c122e" }
}
