import QtQuick
import QtQml.Models
import Quickshell
import Quickshell.Wayland
import "../components"
import "MediaDeckPortableMediaPolicy.js" as PortableWork
import "MediaDeckRigidCarrierRotation.js" as RigidRotation
import "../components/MediaCassettePhysical.js" as Physical

PanelWindow {
    id: window
    objectName: "mediaDeckLooseCassette"
    property var token: null
    property var desktopResumeHold:null
    property var resumedOutputProof:null
    property bool desktopSaveEnabled: false
    property bool desktopSaveHeld: false
    property bool sourceReturnEnabled: false
    property bool sourceReturnPending: false
    signal sourceReturnRequested(var exact)
    readonly property bool desktopSaveIdle: !!token && !sourceReturnPending && !transferring && !mountedProjection
        && !receiving && !cassetteDepart.running && !grip.pressed && !mountedPointer.pressed
    signal desktopSaveRequested(var exact)
    property var receiptValid: Physical.valid
    property Component payloadArtwork: null
    property bool cassetteCutouts: true
    property bool wheelRotationEnabled: false
    property int quarterTurns: 0
    property real angleOffset:0
    readonly property real looseAngle:quarterTurns*90+angleOffset
    readonly property bool freeAngle:Math.abs(angleOffset)>.001
    readonly property bool turned:quarterTurns!==0||freeAngle
    readonly property bool sideways:!freeAngle&&quarterTurns%2===1
    readonly property var rotatedExtent:RigidRotation.extent(token?.width??0,token?.height??0,looseAngle)
    readonly property real poseWidth:freeAngle?rotatedExtent.width:((sideways?token?.height:token?.width)??0)
    readonly property real poseHeight:freeAngle?rotatedExtent.height:((sideways?token?.width:token?.height)??0)
    function rotateLoose(step) {
        if (!wheelRotationEnabled || !token || !parkedOutput || desktopSaveHeld || sourceReturnPending || transferring
                || receiving || mountedProjection || acceptsSeat || cassetteDepart.running
                || grip.pressed || mountedPointer.pressed || !step) return false;
        const next=RigidRotation.next(looseAngle,step);if(!next)return false;
        const angle=next.quarterTurns*90+next.offset,b=RigidRotation.extent(token.width,token.height,angle);
        const wide=b.width,tall=b.height;
        if (wide>parkedOutput.width || tall>parkedOutput.height) return false;
        const cx=position.x+poseWidth/2,cy=position.y+poseHeight/2;
        quarterTurns=next.quarterTurns;angleOffset=next.offset;
        position=Qt.point(Math.max(0,Math.min(parkedOutput.width-wide,cx-wide/2)),
                          Math.max(0,Math.min(parkedOutput.height-tall,cy-tall/2)));
        poseDragged();return true;
    }
    function rotatedCutout(x,y,w,h) {
        if (quarterTurns===1) return Qt.rect(token.height-y-h,x,h,w);
        if (quarterTurns===2) return Qt.rect(token.width-x-w,token.height-y-h,w,h);
        if (quarterTurns===3) return Qt.rect(y,token.width-x-w,h,w);
        return Qt.rect(x,y,w,h);
    }
    property string mediaNoun: "PX-7 cassette"
    property string mountedAccessibleName: mediaNoun + (mountedMiddleClick
        ? ". Middle-click to feed a staged cassette, or right-click to eject."
        : ". Pull to remove, slide in to seat, or right-click to eject.")
    property var output: null
    property var parkedOutput: null
    property bool warm: false
    property bool mountedMiddleClick: false
    property bool mountedGestureOnly: false
    property bool mountedLeftClick: false
    property rect mountedGrip: Qt.rect(0,0,0,0)
    property rect heldGrip: Qt.rect(0,0,0,0)
    signal mountedPressed(point pointer, int button)
    signal mountedMoved(point pointer)
    signal mountedReleased(point pointer, int button)
    signal mountedCanceled()
    readonly property rect effectiveMountedGrip: desktopResumeHold ? Qt.rect(0,0,0,0) : (heldGrip.width > 0 ? heldGrip : mountedGrip)
    property point position: Qt.point(0,0)
    property point offset: Qt.point(0,0)
    property bool transferring: false
    property bool mountedProjection: false
    property bool receiving: false
    property point departureFrom
    property point departureTo
    property real departureProgress: 1
    property real upwardDepartureCut: -1
    property real downwardDepartureCut: -1
    readonly property bool departureClipped: upwardDepartureCut>=0 || downwardDepartureCut>=0
    onDepartureProgressChanged: {
        position = Qt.point(departureFrom.x+(departureTo.x-departureFrom.x)*departureProgress,
            departureFrom.y+(departureTo.y-departureFrom.y)*departureProgress);
    }
    NumberAnimation {
        id: cassetteDepart
        target: window; property: "departureProgress"; from: 0; to: 1
        duration: 240; easing.type:Easing.OutCubic
        onFinished: { window.upwardDepartureCut=-1; window.downwardDepartureCut=-1; }
    }
    property bool acceptsSeat: false
    readonly property rect pose: Qt.rect(position.x,position.y,poseWidth,poseHeight)
    // Creating a new layer surface during a Wayland press can drop the
    // opener's implicit grab. Keep this empty-masked surface already mapped
    // while the slot can initiate a pull; a parked token keeps it alive.
    screen: token && resumedOutputProof ? parkedOutput : parkedOutput ?? output
    visible: !!screen && (warm || !!token)
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    focusable: false
    exclusionMode: ExclusionMode.Ignore
    property bool portableOrderPulse: false
    property bool workingMode:true
    readonly property bool raisedForWork: looseLayerState.raisedForWork
    property QtObject looseLayerState: MediaDeckPortableLayerState {
        eligible: !!window.token
        workingMode: window.workingMode
        grabActive: window.portableGrabActive
        orderPulse: window.portableOrderPulse
    }
    readonly property bool portableGrabActive: grip.pressed || mountedPointer.pressed || transferring
    readonly property bool portableOrderEligible: visible && !!token && !mountedProjection && !receiving
        && workingMode && raisedForWork
    readonly property string portableLayer: looseLayerState.layer
    WlrLayershell.layer: portableLayer==="top" ? WlrLayer.Top
        : portableLayer==="overlay" ? WlrLayer.Overlay : WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    signal poseDragged()
    signal poseReleased(bool commit)

    function reserveDesktopResume(payload, at, exactOutput) {
        if (token || desktopResumeHold || transferring || receiving || mountedPointer.pressed
                || !receiptValid(payload) || !exactOutput?.name
                || ![exactOutput.width,exactOutput.height,at.x,at.y].every(Number.isFinite)
                || at.x<0 || at.y<0 || at.x+payload.width>exactOutput.width || at.y+payload.height>exactOutput.height)
            return null;
        const proof=Object.freeze({name:exactOutput.name,width:exactOutput.width,height:exactOutput.height});
        const reservation=Object.freeze({payload,at,proof});
        desktopResumeHold=reservation;
        return reservation;
    }
    function finishDesktopResume(reservation, confirmed) {
        if (!reservation || desktopResumeHold!==reservation) return false;
        desktopResumeHold=null;
        if (!confirmed) return true;
        // Every other takeOut/park path is refused while this reservation
        // owns the empty slot. Keep the original output identity even if
        // disconnected; do not silently move the token to another screen.
        resumedOutputProof=reservation.proof;
        parkedOutput=Qt.binding(()=>Quickshell.screens.find(s=>PortableWork.sameOutput(s,window.resumedOutputProof)) ?? null);
        position=reservation.at;
        quarterTurns=0;angleOffset=0;
        token=reservation.payload;
        return true;
    }
    function takeOut(payload, anchor, pointer) {
        if (token || desktopResumeHold || !output || !receiptValid(payload) || ![anchor.x,anchor.y,pointer.x,pointer.y].every(Number.isFinite)
                || payload.width > output.width || payload.height > output.height) return false;
        parkedOutput = output;
        quarterTurns = 0;angleOffset=0;
        token = payload;
        position = anchor;
        offset = Qt.point(pointer.x-anchor.x,pointer.y-anchor.y);
        transferring = true;
        poseDragged();
        return true;
    }
    function move(pointer) {
        if (!token || !parkedOutput || ![pointer.x,pointer.y].every(Number.isFinite)) return;
        const w=parkedOutput.width-poseWidth, h=parkedOutput.height-poseHeight;
        position = Qt.point(Math.max(0,Math.min(w,pointer.x-offset.x)),
                            Math.max(0,Math.min(h,pointer.y-offset.y)));
        poseDragged();
    }
    function finish(commit = true) {
        if (!token) return;
        transferring = false;
        poseReleased(commit);
    }
    function park(payload, at, from = null, upwardCut = -1, turns = 0, downwardCut = -1) {
        if (token || desktopResumeHold || !output || !receiptValid(payload) || ![at.x,at.y].every(Number.isFinite)
                || ![0,1,3].includes(turns) || (turns && !wheelRotationEnabled)) return false;
        const w=turns ? payload.height : payload.width, h=turns ? payload.width : payload.height;
        if (at.x<0 || at.y<0 || at.x+w>output.width || at.y+h>output.height
                || (turns && from && (from.x<0 || from.y<0 || from.x+w>output.width || from.y+h>output.height)))
            return false;
        cassetteDepart.stop();
        upwardDepartureCut = Number.isFinite(upwardCut) && upwardCut>=0 && from ? upwardCut : -1;
        downwardDepartureCut = Number.isFinite(downwardCut) && downwardCut>=0 && from ? downwardCut : -1;
        parkedOutput = output;
        position = at;
        quarterTurns = turns;angleOffset=0;
        token = payload;
        if (from) {
            departureFrom = from;
            departureTo = at;
            departureProgress = 0;
            position = from;
            cassetteDepart.start();
        }
        return true;
    }
    function returnParkedExact(expected,from,to) {
        if (token!==expected || !parkedOutput || transferring || turned
                || ![from.x,from.y,to.x,to.y].every(Number.isFinite)
                || to.x<0 || to.y<0 || to.x+token.width>parkedOutput.width
                || to.y+token.height>parkedOutput.height) return false;
        cassetteDepart.stop();
        upwardDepartureCut = -1;
        downwardDepartureCut = -1;
        receiving=mountedProjection=acceptsSeat=false;
        departureFrom=from;
        departureTo=to;
        departureProgress=0;
        position=from;
        cassetteDepart.start();
        return true;
    }
    function retire(expected) {
        if (token !== expected) return false;
        token = null;
        if (resumedOutputProof) { resumedOutputProof=null; parkedOutput=null; }
        quarterTurns = 0;angleOffset=0;
        upwardDepartureCut=-1;
        downwardDepartureCut=-1;
        acceptsSeat = mountedProjection = receiving = false;
        return true;
    }

    // The source pointer retains its native grab until release; this mask
    // only belongs to the parked copy or that window's own active grab.
    component TapeBand: Region {
        required property real bandY
        required property real bandHeight
        property real inset: 0
        x: Math.ceil(window.pose.x+inset)
        y: Math.floor(window.pose.y+bandY)
        width: !window.freeAngle && !window.departureClipped && !window.transferring && !window.receiving && (!window.mountedProjection || grip.pressed)
            ? Math.max(0,Math.floor(window.pose.width-2*inset)) : 0
        height: width > 0 ? Math.ceil(bandHeight) : 0
        intersection: Intersection.Combine
    }
    component TapeCutout: Region {
        required property real originX
        required property real originY
        required property real span
        required property real rise
        readonly property rect local: {
            const s=window.token?.scale ?? 0;
            return s ? window.rotatedCutout(originX*s,originY*s,span*s,rise*s) : Qt.rect(0,0,0,0);
        }
        x: Math.ceil(window.pose.x+local.x)
        y: Math.ceil(window.pose.y+local.y)
        // A hidden/staged loose copy must not subtract its old cutout
        // rectangles from the independent mounted cassette grip.
        width: window.cassetteCutouts && !window.freeAngle && !window.departureClipped
            && !window.transferring && !window.receiving && (!window.mountedProjection || grip.pressed)
            ? Math.floor(local.width) : 0
        height: Math.floor(local.height)
        intersection: Intersection.Subtract
    }
    readonly property bool freeMaskActive:freeAngle&&!!token&&!departureClipped&&!transferring&&!receiving&&(!mountedProjection||grip.pressed)
    readonly property var freeMaskBands:freeMaskActive?RigidRotation.bands(token.width,token.height,token.scale,looseAngle,cassetteCutouts):[]
    mask: Region {
        id:tapeMask
        Region {
            x: Math.floor(window.effectiveMountedGrip.x)
            y: Math.floor(window.effectiveMountedGrip.y)
            width: window.effectiveMountedGrip.width>0 ? Math.ceil(window.effectiveMountedGrip.x+window.effectiveMountedGrip.width)-x : 0
            height: window.effectiveMountedGrip.height>0 ? Math.ceil(window.effectiveMountedGrip.y+window.effectiveMountedGrip.height)-y : 0
            intersection: Intersection.Combine
        }
        TapeBand { bandY: 0; bandHeight: 4; inset: 5 }
        TapeBand { bandY: 4; bandHeight: Math.max(0,window.pose.height-8); inset: .75 }
        TapeBand { bandY: Math.max(0,window.pose.height-4); bandHeight: 4; inset: 5 }
        TapeCutout { originX: 54; originY: 122; span: 4; rise: 4 }
        TapeCutout { originX: 168; originY: 122; span: 4; rise: 4 }
        TapeCutout { originX: 77; originY: 119; span: 6; rise: 6 }
        TapeCutout { originX: 143; originY: 119; span: 6; rise: 6 }
    }

    Instantiator {
        model:window.freeMaskBands
        delegate:Region {
            required property var modelData
            x:Math.ceil(window.pose.x+modelData.x);y:Math.floor(window.pose.y+modelData.y)
            width:modelData.width;height:modelData.height
            intersection:modelData.subtract?Intersection.Subtract:Intersection.Combine
        }
        onObjectAdded:(index,region)=>tapeMask.regions.push(region)
        onObjectRemoved:(index,region)=>tapeMask.regions=Array.from(tapeMask.regions).filter(other=>other!==region)
    }

    MouseArea {
        id: mountedPointer
        enabled: !window.desktopResumeHold
        x: window.effectiveMountedGrip.x; y: window.effectiveMountedGrip.y
        width: window.effectiveMountedGrip.width; height: window.effectiveMountedGrip.height
        acceptedButtons: (!window.mountedGestureOnly || window.mountedLeftClick ? Qt.LeftButton : Qt.NoButton) | Qt.RightButton
            | (window.mountedMiddleClick ? Qt.MiddleButton : Qt.NoButton)
        preventStealing: true
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        Accessible.name: window.mountedAccessibleName
        property point gestureStart
        property bool gestureMoved: false
        onPressed: mouse => {
            gestureStart=Qt.point(mouse.x,mouse.y); gestureMoved=false;
            window.heldGrip = window.mountedGrip;
            window.mountedPressed(mapToItem(window.contentItem,mouse.x,mouse.y),mouse.button);
        }
        onPositionChanged: mouse => {
            if ((window.mountedMiddleClick || window.mountedGestureOnly) && Math.hypot(mouse.x-gestureStart.x,mouse.y-gestureStart.y)>6)
                gestureMoved=true;
            if (!window.mountedGestureOnly && (pressedButtons & Qt.LeftButton))
                window.mountedMoved(mapToItem(window.contentItem,mouse.x,mouse.y));
        }
        onReleased: mouse => {
            if (window.mountedGestureOnly ? !gestureMoved
                    : (!window.mountedMiddleClick || mouse.button===Qt.LeftButton || !gestureMoved))
                window.mountedReleased(mapToItem(window.contentItem,mouse.x,mouse.y),mouse.button);
            else window.mountedCanceled();
            window.heldGrip = Qt.rect(0,0,0,0);
        }
        onCanceled: {
            window.mountedCanceled();
            window.heldGrip = Qt.rect(0,0,0,0);
        }
    }

    Item {
        id: article
        objectName: "mediaDeckLooseCassetteArticle"
        x: window.pose.x; y: window.pose.y
        width: window.pose.width; height: window.pose.height
        opacity: window.mountedProjection ? 0 : 1
        Item {
            width:parent.width
            readonly property real lowerInset: window.downwardDepartureCut>=0
                ? Math.max(0,Math.min(article.height,window.downwardDepartureCut-article.y)) : 0
            y: lowerInset
            height: (window.upwardDepartureCut>=0
                ? Math.max(0,Math.min(article.height,window.upwardDepartureCut-article.y)) : article.height)-lowerInset
            clip:window.departureClipped
            MediaDeckLooseMediaShadow {
                width: article.width
                height: article.height
                y: -parent.lowerInset
                round: false
                visible: !!window.token && !window.payloadArtwork && !window.freeAngle
                elevation: window.transferring || grip.dragged || cassetteDepart.running ? .55 : 0
            }
            Item {
                x: (article.width-width)/2
                // Keep the immutable receipt in its canonical orientation;
                // the parked face, drag bounds and mask rotate around it.
                y: (article.height-height)/2-parent.lowerInset
                width: window.token?.width ?? 0; height: window.token?.height ?? 0
                rotation: window.looseAngle
                MediaDeckLooseMediaShadow {
                    anchors.fill:parent;round:false;visible:window.freeAngle&&!!window.token&&!window.payloadArtwork
                    elevation:window.transferring||grip.dragged||cassetteDepart.running ? .55 : 0
                }
                MediaCassettePhysicalFace { physicalCassette: window.payloadArtwork ? null : window.token }
                Loader {
                    width:parent.width; height:parent.height
                    sourceComponent:window.token ? window.payloadArtwork : null
                }
            }
        }
        HoverHandler { id: saveHover }
        MediaDeckDesktopSaveKey {
            anchors.horizontalCenter:parent.horizontalCenter
            y:parent.height*.54
            z:1
            pending:window.desktopSaveHeld
            visible:(window.desktopSaveEnabled || pending) && (saveHover.hovered || pending)
                && !!window.token && !window.transferring && !window.receiving
                && !grip.pressed && !cassetteDepart.running && parent.width>=64
            onRequested: if (window.desktopSaveEnabled && window.desktopSaveIdle && !pending)
                window.desktopSaveRequested(window.token)
        }
        MouseArea {
            id: grip
            anchors.fill: parent
            containmentMask:QtObject {function contains(p:point):bool {return !window.freeAngle||!!window.token&&RigidRotation.contains(window.token.width,window.token.height,window.token.scale,window.looseAngle,window.cassetteCutouts,p);}}
            // Opacity zero does not disable QML hit testing. While the
            // mounted projection owns the visible face, retain only an
            // already-active loose drag, never accept another hidden press.
            enabled: !window.desktopSaveHeld && !window.sourceReturnPending && !window.departureClipped
                && !window.transferring && !window.receiving && (!window.mountedProjection || pressed)
            acceptedButtons: Qt.LeftButton | (window.sourceReturnEnabled ? Qt.RightButton : Qt.NoButton)
            preventStealing: true
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            Accessible.name: "Move the loose " + window.mediaNoun
            Accessible.description: window.token?.folder ?? window.token?.name ?? ""
            property point down
            property bool dragged: false
            property var returnReceipt: null
            property bool returnPress:false
            onPressed: mouse => {
                returnReceipt=null;
                returnPress=mouse.button===Qt.RightButton;
                if (returnPress) {
                    down=mapToItem(window.contentItem,mouse.x,mouse.y);
                    dragged=false;
                    if (!cassetteDepart.running && !window.mountedProjection && !window.acceptsSeat)
                        returnReceipt=window.token;
                    return;
                }
                cassetteDepart.stop();
                window.offset = Qt.point(mouse.x,mouse.y);
                down = mapToItem(window.contentItem,mouse.x,mouse.y);
                dragged = false;
            }
            onPositionChanged: mouse => {
                if (!pressed) return;
                const p = mapToItem(window.contentItem,mouse.x,mouse.y);
                const dx = p.x-down.x, dy = p.y-down.y;
                dragged = dragged || dx*dx+dy*dy >= 16;
                if (dragged && (pressedButtons & Qt.LeftButton)) window.move(p);
            }
            onReleased: mouse => {
                if (mouse.button===Qt.RightButton) {
                    const exact=returnReceipt;
                    returnReceipt=null;returnPress=false;
                    if (!dragged && containsMouse && exact && exact===window.token && window.sourceReturnEnabled)
                        window.sourceReturnRequested(exact);
                    return;
                }
                if (dragged) window.move(mapToItem(window.contentItem,mouse.x,mouse.y));
                window.finish(dragged);
            }
            onCanceled: { if (!returnPress) window.finish(false); returnReceipt=null; returnPress=false; }
            onWheel: wheel => {
                wheel.accepted = wheel.angleDelta.y !== 0 && window.rotateLoose(wheel.angleDelta.y);
            }
        }
    }
}
