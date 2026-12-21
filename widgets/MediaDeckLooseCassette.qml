import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "../components/MediaCassettePhysical.js" as Physical

PanelWindow {
    id: window
    objectName: "mediaDeckLooseCassette"
    property var token: null
    property bool desktopSaveEnabled: false
    property bool desktopSaveHeld: false
    readonly property bool desktopSaveIdle: !!token && !transferring && !mountedProjection
        && !receiving && !cassetteDepart.running && !grip.pressed && !mountedPointer.pressed
    signal desktopSaveRequested(var exact)
    property var receiptValid: Physical.valid
    property Component payloadArtwork: null
    property bool cassetteCutouts: true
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
    readonly property rect effectiveMountedGrip: heldGrip.width > 0 ? heldGrip : mountedGrip
    property point position: Qt.point(0,0)
    property point offset: Qt.point(0,0)
    property bool transferring: false
    property bool mountedProjection: false
    property bool receiving: false
    property point departureFrom
    property point departureTo
    property real departureProgress: 1
    property real upwardDepartureCut: -1
    onDepartureProgressChanged: {
        position = Qt.point(departureFrom.x+(departureTo.x-departureFrom.x)*departureProgress,
            departureFrom.y+(departureTo.y-departureFrom.y)*departureProgress);
    }
    NumberAnimation {
        id: cassetteDepart
        target: window; property: "departureProgress"; from: 0; to: 1
        duration: 240; easing.type:Easing.OutCubic
        onFinished:window.upwardDepartureCut=-1
    }
    property bool acceptsSeat: false
    readonly property rect pose: Qt.rect(position.x,position.y,token?.width ?? 0,token?.height ?? 0)
    // Creating a new layer surface during a Wayland press can drop the
    // opener's implicit grab. Keep this empty-masked surface already mapped
    // while the slot can initiate a pull; a parked token keeps it alive.
    screen: parkedOutput ?? output
    visible: !!(parkedOutput ?? output) && (warm || !!token)
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    focusable: false
    exclusionMode: ExclusionMode.Ignore
    property bool portableOrderPulse: false
    readonly property bool portableGrabActive: grip.pressed || mountedPointer.pressed || transferring
    readonly property bool portableOrderEligible: visible && !!token && !mountedProjection && !receiving
    WlrLayershell.layer: portableOrderPulse ? WlrLayer.Top : WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    signal poseDragged()
    signal poseReleased(bool commit)

    function takeOut(payload, anchor, pointer) {
        if (token || !output || !receiptValid(payload) || ![anchor.x,anchor.y,pointer.x,pointer.y].every(Number.isFinite)
                || payload.width > output.width || payload.height > output.height) return false;
        parkedOutput = output;
        token = payload;
        position = anchor;
        offset = Qt.point(pointer.x-anchor.x,pointer.y-anchor.y);
        transferring = true;
        poseDragged();
        return true;
    }
    function move(pointer) {
        if (!token || !parkedOutput || ![pointer.x,pointer.y].every(Number.isFinite)) return;
        const w=parkedOutput.width-token.width, h=parkedOutput.height-token.height;
        position = Qt.point(Math.max(0,Math.min(w,pointer.x-offset.x)),
                            Math.max(0,Math.min(h,pointer.y-offset.y)));
        poseDragged();
    }
    function finish(commit = true) {
        if (!token) return;
        transferring = false;
        poseReleased(commit);
    }
    function park(payload, at, from = null, upwardCut = -1) {
        if (token || !output || !receiptValid(payload) || ![at.x,at.y].every(Number.isFinite)
                || at.x < 0 || at.y < 0 || at.x+payload.width > output.width
                || at.y+payload.height > output.height) return false;
        cassetteDepart.stop();
        upwardDepartureCut = Number.isFinite(upwardCut) && upwardCut>=0 && from ? upwardCut : -1;
        parkedOutput = output;
        position = at;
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
        if (token!==expected || !parkedOutput || transferring
                || ![from.x,from.y,to.x,to.y].every(Number.isFinite)
                || to.x<0 || to.y<0 || to.x+token.width>parkedOutput.width
                || to.y+token.height>parkedOutput.height) return false;
        cassetteDepart.stop();
        upwardDepartureCut = -1;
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
        upwardDepartureCut=-1;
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
        width: window.upwardDepartureCut<0 && !window.transferring && !window.receiving && (!window.mountedProjection || grip.pressed)
            ? Math.max(0,Math.floor(window.pose.width-2*inset)) : 0
        height: width > 0 ? Math.ceil(bandHeight) : 0
        intersection: Intersection.Combine
    }
    component TapeCutout: Region {
        required property real originX
        required property real originY
        required property real span
        required property real rise
        x: Math.ceil(window.pose.x+originX*(window.token?.scale ?? 0))
        y: Math.ceil(window.pose.y+originY*(window.token?.scale ?? 0))
        width: window.token && window.cassetteCutouts ? Math.floor(span*window.token.scale) : 0
        height: window.token ? Math.floor(rise*window.token.scale) : 0
        intersection: Intersection.Subtract
    }
    mask: Region {
        Region {
            x: Math.floor(window.effectiveMountedGrip.x)
            y: Math.floor(window.effectiveMountedGrip.y)
            width: Math.ceil(window.effectiveMountedGrip.width)
            height: Math.ceil(window.effectiveMountedGrip.height)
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

    MouseArea {
        id: mountedPointer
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
            height:window.upwardDepartureCut>=0
                ? Math.max(0,Math.min(article.height,window.upwardDepartureCut-article.y)) : article.height
            clip:window.upwardDepartureCut>=0
            MediaCassettePhysicalFace { physicalCassette: window.payloadArtwork ? null : window.token }
            Loader {
                width:article.width; height:article.height
                sourceComponent:window.token ? window.payloadArtwork : null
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
            enabled: !window.desktopSaveHeld && window.upwardDepartureCut<0 && !window.transferring && !window.receiving
            acceptedButtons: Qt.LeftButton
            preventStealing: true
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            Accessible.name: "Move the loose " + window.mediaNoun
            Accessible.description: window.token?.folder ?? window.token?.name ?? ""
            property point down
            property bool dragged: false
            onPressed: mouse => {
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
                if (dragged) window.move(p);
            }
            onReleased: mouse => {
                if (dragged) window.move(mapToItem(window.contentItem,mouse.x,mouse.y));
                window.finish(dragged);
            }
            onCanceled: window.finish(false)
        }
    }
}
