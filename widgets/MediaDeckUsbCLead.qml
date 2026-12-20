import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "MediaDeckCordGeometry.js" as Cord

// A mechanical USB-C demonstration. No registration with the analog patchbay.
PanelWindow {
    id: lead
    required property var sourceScreen
    required property string cordId
    property var registry: null
    property string initialSocket: ""
    property var initialA: null
    property var initialB: null
    // Layer-shell width/height may be zero until this overlay is mapped.
    readonly property real outputWidth: sourceScreen?.width ?? 0
    readonly property real outputHeight: sourceScreen?.height ?? 0
    property bool stockReservationResolved: false
    function reserveInitialSocket() {
        if (stockReservationResolved || !initialSocket || !registry
                || !registry.rows.some(row => row.key === initialSocket && row.kind === "usb-c")) return;
        // Try once after the typed port exists; later intentional unplugs stay unplugged.
        stockReservationResolved = true;
        registry.reserveStock(initialSocket, a.headId, "usb-c");
        if (registry.claims[initialSocket] !== a.headId) a.detachUnclaimedStock();
    }
    Component.onCompleted: reserveInitialSocket()
    onRegistryChanged: Qt.callLater(reserveInitialSocket)
    Connections {
        target: lead.registry
        function onRowsChanged() { lead.reserveInitialSocket(); }
    }
    Component.onDestruction: {
        registry?.release(cordId + ":a"); registry?.release(cordId + ":b");
        if (registry?.activeHead === cordId + ":a" || registry?.activeHead === cordId + ":b")
            registry.activeHead = "";
    }
    required property real hardwareScale
    readonly property real scaleFactor: Math.max(.6, hardwareScale)
    property Item captured: null
    property bool cordsVisible: true
    readonly property bool paintHeads: cordsVisible || !!captured
    readonly property var factoryLauncher: {
        if (!initialSocket || !sourceScreen) return null;
        const row = registry?.rows.find(p => p.key === initialSocket && p.kind === "usb-c");
        // Source rows are output-filtered, and only the owning stock head can
        // use the closed mouth before a real socket has ever been painted.
        return Cord.closedLauncherContact(row?.launcherFace, sourceScreen, sourceScreen,
            registry?.claims?.[initialSocket] === a.headId, null, true, false);
    }
    function known(end) {
        const p = end?.point;
        return p && p.x >= 0 && p.y >= 0 && p.x < outputWidth && p.y < outputHeight;
    }
    screen: sourceScreen
    visible: !!sourceScreen && paintHeads && (a.visible || b.visible || (cordsVisible && !!route))
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    focusable: false
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {
        HeadRegion { head: a }
        HeadRegion { head: b }
    }
    component HeadRegion: Region {
        required property Item head
        x: Math.floor(head.x)
        y: Math.floor(head.y)
        width: head.enabled && head.visible ? Math.ceil(head.width) : 0
        height: head.enabled && head.visible ? Math.ceil(head.height) : 0
        intersection: Intersection.Combine
    }
    MediaDeckVisualPatchRegistry { id: steering }
    // A covered socket hides its head, not the attached cable or its claim.
    readonly property var route: a.cordEnd && b.cordEnd
        && (a.visible || b.visible || (known(a.cordEnd) && known(b.cordEnd)))
        ? Cord.solve(a.cordEnd.point,a.cordEnd.axis,b.cordEnd.point,b.cordEnd.axis) : null
    MediaDeckRubberLead {
        objectName: "mediaDeckDigitalRubberLead"
        cordsVisible: lead.cordsVisible
        z: -1
        readonly property var crop: Cord.bounds(lead.route, 5)
        x: crop.x; y: crop.y; width: crop.width; height: crop.height
        run: Cord.svg(lead.route,x,y)
        startScale: lead.scaleFactor; endScale: startScale
        heldEnd: a.pulled ? 1 : b.pulled ? -1 : 0
    }
    Plug { id: a; objectName: lead.initialSocket ? "mediaDeckDigitalPlugA" : headId
        socketKey: lead.initialSocket; isFirst: true; looseHome: lead.initialA }
    Plug { id: b; objectName: lead.initialSocket ? "mediaDeckDigitalPlugB" : headId
        looseHome: lead.initialB }
    component Plug: MediaDeckJackPullArea {
        id: plug
        z: pressed || pulled ? 3 : 0
        readonly property string headId: lead.cordId + (isFirst ? ":a" : ":b")
        property var looseHome: null
        property bool isFirst: false
        property string socketKey: ""
        MediaDeckCordGrip { id: grip }
        readonly property bool parked: !!grip.parkedOn(headId, lead.sourceScreen)
        property var lastCoveredEnd: null
        readonly property bool hasClaim: !!socketKey && lead.registry?.claims?.[socketKey] === headId
        function socketAngle(row) { return row?.angle ?? 180; }
        function rememberFitted() {
            if (!fitted || pulled) return;
            const axis = steering.normal(socketAngle(fitted));
            lastCoveredEnd = {key:socketKey, screen:lead.sourceScreen,
                point:Qt.point(fitted.seat.x + axis.x*2, fitted.seat.y + axis.y*2), axis};
        }
        onFittedChanged: rememberFitted()
        Component.onCompleted: { rememberFitted(); rememberLooseHome(); }
        readonly property var coveredEvidence: hasClaim && lastCoveredEnd?.key === socketKey
            && lastCoveredEnd.screen === lead.sourceScreen && lead.known(lastCoveredEnd)
            ? lastCoveredEnd : null
        readonly property var launcherMouth: {
            if (fitted) return null;
            if (isFirst && socketKey === lead.initialSocket && lead.factoryLauncher)
                return lead.factoryLauncher;
            if (!coveredEvidence) return null;
            const row = lead.registry?.rows.find(p => p.key === socketKey && p.kind === "usb-c");
            const mate = isFirst ? b.coveredEvidence : a.coveredEvidence;
            return Cord.closedLauncherContact(row?.launcherFace, coveredEvidence.screen, lead.sourceScreen,
                true, mate?.point ?? null, lead.cordsVisible, grip.active);
        }
        readonly property var cordEnd: grip.endpoint(visible, {point: tail, axis},
            coveredEvidence)
        readonly property var fitted: lead.registry?.seated(socketKey, "usb-c", headId) ?? null
        readonly property var initial: lead.registry?.rows.find(row => row.visible && row.kind === "usb-c"
            && (!lead.initialSocket || row.key === lead.initialSocket)) ?? null
        readonly property var factoryLooseMouth: !isFirst ? lead.factoryLauncher : null
        onFactoryLooseMouthChanged: rememberLooseHome()
        property var savedLooseHome: null
        function rememberLooseHome() {
            const origin = factoryLooseMouth?.point ?? initial?.seat;
            if (!looseHome && !savedLooseHome && origin && !socketKey)
                savedLooseHome = Qt.point(Math.max(16, Math.min(lead.outputWidth - 24,
                    origin.x + (origin.x > lead.outputWidth*.5 ? -1 : 1)*60*lead.scaleFactor)),
                    Math.max(sleeveLength+5, Math.min(lead.outputHeight-5,
                        origin.y + (factoryLooseMouth?.outward.y ?? -1)*36*lead.scaleFactor)));
        }
        onInitialChanged: rememberLooseHome()
        readonly property point restSeat: fitted?.seat ?? (launcherMouth ? Qt.point(launcherMouth.point.x, launcherMouth.point.y) : null) ?? (parked ? grip.parkedPose.tip
            : looseHome ?? savedLooseHome ?? (initial
                ? Qt.point(Math.min(lead.outputWidth-sleeveWidth,initial.seat.x + sleeveWidth*1.65),initial.seat.y-sleeveLength*.65)
                : Qt.point(-1,-1)))
        readonly property real restAngle: !fitted && parked ? grip.parkedPose.angle
            : launcherMouth?.angle ?? socketAngle(fitted)
        property bool hasTransitionHome: false
        readonly property bool canTransitionHome: hasClaim && !!(fitted || launcherMouth)
        onCanTransitionHomeChanged: if (canTransitionHome && !hasTransitionHome)
            Qt.callLater(() => { hasTransitionHome = true; })
        readonly property bool animateHome: hasTransitionHome && canTransitionHome && !grip.active && !lead.captured
        property real paintedRestX: restSeat.x
        property real paintedRestY: restSeat.y
        readonly property point paintedRestSeat: Qt.point(paintedRestX, paintedRestY)
        Behavior on paintedRestX {
            enabled: plug.animateHome
            NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
        }
        Behavior on paintedRestY {
            enabled: plug.animateHome
            NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
        }
        property real paintedRestAngle: restAngle
        Behavior on paintedRestAngle {
            enabled: plug.animateHome
            RotationAnimation { duration: 160; direction: RotationAnimation.Shortest }
        }
        readonly property point seat: pulled ? grip.tip : paintedRestSeat
        readonly property real drawAngle: pulled ? grip.angle : paintedRestAngle
        readonly property point axis: steering.normal(drawAngle)
        // Join a few painted pixels inside the overmold; rotating head and
        // rope use one transformed tip/axis instead of disconnected offsets.
        readonly property real sleeveWidth: 27 * lead.scaleFactor
        readonly property real sleeveLength: 62 * lead.scaleFactor
        readonly property real reliefJoin: sleeveLength - 3 * lead.scaleFactor
        // Same five-unit painted overlap as the analog barrel, independently
        // of pointer depth and the exact typed insertion point.
        readonly property real paintedCordJoin: sleeveLength - 5 * lead.scaleFactor
        readonly property point tail: Qt.point(seat.x + axis.x * paintedCordJoin, seat.y + axis.y * paintedCordJoin)
        readonly property bool contacting: pulled ? !!grip.candidate : !!fitted || !!launcherMouth
        // The Qt/Wayland box follows the rotated parked barrel and stays
        // anchored to the original pickup frame while Qt owns the drag.
        readonly property point hitTip: grip.context?.tip ?? paintedRestSeat
        readonly property real hitAngle: grip.context?.angle ?? drawAngle
        readonly property rect hitBox: grip.bounds(hitTip, hitAngle, sleeveWidth, sleeveLength)
        x: hitBox.x
        y: hitBox.y
        width: hitBox.width
        height: hitBox.height
        visible: lead.paintHeads && (pickedOrPaintable && (!socketKey || !!fitted || !!launcherMouth || pulled))
        readonly property bool pickedOrPaintable: pulled || (parked || !!launcherMouth || !!looseHome || !!savedLooseHome || !!initial)
            && x+width>0 && x<lead.outputWidth && y+height>0 && y<lead.outputHeight
        enabled: visible
        pickupAllowed: lead.cordsVisible && lead.captured===null && !lead.registry?.activeHead
        pointerSpace: lead.contentItem
        Accessible.role: Accessible.Graphic
        Accessible.name: "Visual USB-C plug " + (isFirst ? "one" : "two")
        property var dockContactAtPickup: null
        onPullArmed: {
            dockContactAtPickup = launcherMouth;
            lead.captured=plug;
            if (lead.registry) lead.registry.activeHead = headId;
            grip.begin({key:headId, screen:lead.sourceScreen, origin:pullOrigin,
                tip:paintedRestSeat, angle:drawAngle}, steering);
        }
        onPullMoved: delta => {
            if (!grip.context || grip.context.screen !== lead.sourceScreen) return;
            const pressedSeat = grip.context.tip;
            const point = Qt.point(pullOrigin.x+delta.x, pullOrigin.y+delta.y);
            // USB sleeves seat directly at the lip, not at the deeper analog tip.
            const raw = Qt.point(Math.max(sleeveWidth/2,Math.min(lead.outputWidth-sleeveWidth/2,pressedSeat.x+delta.x)),
                Math.max(4,Math.min(lead.outputHeight-4,pressedSeat.y+delta.y)));
            const state = grip.sample(delta, point, {depth:reliefJoin, rigidTip:raw, canFit:false});
            const approach = lead.registry?.nearest(raw,"usb-c",headId,26) ?? null;
            const magnet = lead.registry?.nearest(raw,"usb-c",headId) ?? null;
            const candidate = magnet ? {id:magnet.key, angle:socketAngle(magnet)} : null;
            grip.aim({point, rigidTip:raw, depth:reliefJoin, seatTip:magnet?.seat ?? null,
                angle:approach ? socketAngle(approach) : state.angle, candidate});
        }
        onPullEnded: (_position,dropped) => {
            const release = grip.finish(headId, lead.sourceScreen, dropped);
            const dockContact = dockContactAtPickup;
            dockContactAtPickup = null;
            if (release && (release.candidate || !Cord.returnedToLauncher(_position, dockContact))) {
                grip.settle(release, {commit: candidate => {
                    socketKey = lead.registry?.commit(candidate?.id ?? "", "usb-c", headId) ?? "";
                    return !!socketKey;
                }});
                rememberFitted();
            }
            if (lead.captured===plug) lead.captured=null;
            if (lead.registry?.activeHead === headId) lead.registry.activeHead = "";
        }
        MediaDeckUsbCPlugHousing {
            x: plug.seat.x - plug.x - width / 2
            y: plug.seat.y - plug.y - height
            width: plug.sleeveWidth
            height: plug.sleeveLength
            transform: Rotation { origin.x: plug.sleeveWidth / 2; origin.y: plug.sleeveLength; angle: plug.drawAngle - 180 }
            scaleFactor: lead.scaleFactor
            pressed: plug.pressed
            hovered: plug.containsMouse
            contacting: plug.contacting
        }
    }
}
