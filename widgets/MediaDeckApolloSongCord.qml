import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "MediaDeckCordGeometry.js" as Cord
import "MediaDeckCordOutputProjection.js" as OutputProjection

// One owner per cable: both endpoints, their active capture, registry
// custody, remembered real contact, parked pose, and common rendering.
// Connector adapters supply physical art and exact typed port operations.
import "ApolloSongCordInventory.js" as LayoutInventory

PanelWindow {
    id: lead
    required property var sourceScreen
    required property string cordId
    required property var portPolicy
    required property var policyRows
    property Component plugArt
    property string ropeName: "apolloSongCord"
    property string endpointLabel: "ApolloSong plug"
    property string firstAccessibilityLabel: ""
    property string secondAccessibilityLabel: ""
    property string firstId: cordId + ":a"
    property string secondId: cordId + ":b"
    property string firstName: firstId
    property string secondName: secondId
    property string switchName: cordId + "PatchCordChannelMode"
    property real headWidth: 27
    property real headLength: 62
    readonly property real pointerDepth: drawDepth
    property real drawDepth: headLength - 5
    property real artPivot: 1
    property real artAngleOffset: -180
    // Optional material overlap behind the metal collar; not a seat offset.
    property real seatedArtInset: 0
    property real firstLooseAngle: 180
    property real secondLooseAngle: 180
    property real minimumScale: .6
    property bool inlineSwitchEnabled: false
    property string channelMode: "stereo"
    property string initialSocket: ""
    property string secondInitialSocket: ""
    property bool firstOutputPicker: false
    property bool traceRequested: false
    property bool allowCoveredPickup: false
    property var coveredLauncherFor: null
    property rect routeOccluder: Qt.rect(0, 0, 0, 0)
    property real routeOccluderCorner: 0
    signal pickFirstOutput()
    property var pickupEvidence: null
    property var allowDrop: null
    signal cableHeadMoved(string head, var evidence)
    signal cableHeadReleased(string head, string socket, bool launcherPickup, var evidence)
    Timer { id: cordTrace; interval: 760 }
    function middleAvailable(own, mate) {
        return cordsVisible && !captured && own.visible && mate.visible
            && (own.hasClaim || mate.hasClaim);
    }
    function middleAction(own, mate) {
        if (!middleAvailable(own,mate)) return;
        if (own.hasClaim && mate.parked) {
            const p = Qt.point(own.tail.x + own.axis.x * (own.sleeveLength + 18),
                own.tail.y + own.axis.y * (own.sleeveLength + 18));
            mate.reelNear(p);
        } else if (own.hasClaim && mate.hasClaim) cordTrace.restart();
    }
    property var initialA: null
    property var initialB: null
    property bool allowFactoryWithoutContact: true
    property string launcherPreference: ""
    property var defaultLooseLauncher: null
    property rect switchOccluder: Qt.rect(0, 0, 0, 0)
    // Layer-shell width/height may be zero until this overlay is mapped.
    readonly property real outputWidth: sourceScreen?.width ?? 0
    readonly property real outputHeight: sourceScreen?.height ?? 0
    readonly property var endpointA: a
    readonly property var endpointB: b
    property bool stockReservationResolved: false
    property bool stockDenied: false
    function reserveInitialSocket() {
        if (stockReservationResolved || !initialSocket || !a?.headId || !portPolicy?.row(initialSocket)) return;
        // Try once after the typed port exists; later intentional unplugs stay unplugged.
        stockReservationResolved = true;
        portPolicy.reserve(initialSocket, a.headId);
        if (secondInitialSocket) portPolicy.reserve(secondInitialSocket, b.headId);
        stockDenied = !portPolicy.owns(initialSocket, a.headId);
    }
    Component.onCompleted: {
        reserveInitialSocket();
        LayoutInventory.register(lead);
    }
    onPortPolicyChanged: Qt.callLater(reserveInitialSocket)
    onPolicyRowsChanged: Qt.callLater(reserveInitialSocket)
    Component.onDestruction: {
        LayoutInventory.unregister(lead);
        portPolicy?.release(firstId);
        portPolicy?.release(secondId);
        portPolicy?.setActive(firstId, false);
        portPolicy?.setActive(secondId, false);
    }
    // Snapshot accepted seats or explicit same-output resting poses. A
    // launcher mouth is never used as a parked destination.
    property bool layoutCatalogued: true
    property string layoutConnector: "usb-c"
    property bool layoutHasInlineMode: false
    property var layoutOccupant: row => row.occupant ?? ""
    function layoutRecord(factory, output) {
        if (!layoutCatalogued || !output || (!factory && captured)) return null;
        const modeCapable = layoutConnector === "analog" && layoutHasInlineMode;
        const isSpawned = /^apollosong-gear-[1-9][0-9]{0,8}$/.test(cordId);
        const unplaced = plug => !isSpawned ? {head:plug.headId, unplaced:true} : null;
        function snapshot(plug, key, origin, angle) {
            if (factory) {
                if (key) return {head:plug.headId, socket:key};
                return known({point:origin}) ? {head:plug.headId, x:origin.x, y:origin.y, angle} : unplaced(plug);
            }
            if (plug.socketKey) return plug.hasClaim ? {head:plug.headId, socket:plug.socketKey} : null;
            const pose = plug.parked ? plug.restSeat : origin ?? plug.savedLoosePose?.tip;
            return known({point:pose}) ? {head:plug.headId, x:pose.x, y:pose.y, angle:plug.restAngle} : unplaced(plug);
        }
        const aRow = snapshot(a, initialSocket, initialA, firstLooseAngle);
        const bRow = snapshot(b, secondInitialSocket, initialB, secondLooseAngle);
        if (!aRow || !bRow) return null;
        return {id:cordId, origin:isSpawned ? "spawned" : "stock",
            kind:modeCapable ? "analog-mode" : layoutConnector,
            mode:modeCapable ? (factory ? "stereo" : channelMode) : null, output, ends:[aRow,bRow]};
    }
    function layoutSockets(output) {
        if (!output) return [];
        const rows = policyRows ?? [];
        return rows.filter(row => (layoutConnector === "usb-c" ? row.kind === "usb-c" : !!row.id))
            .map(row => {
                const id = row.id ?? row.key;
                const knownClaim = layoutOccupant(row);
                return {id, connector:layoutConnector, output, exposed:row.visible === true,
                    occupant:(portPolicy.owns(id, firstId) ? firstId : portPolicy.owns(id,secondId) ? secondId
                        : knownClaim || "")};
            });
    }
    // Only the visual Gear workspace opts in. Stock/audio owners are
    // allowed to match a preview unchanged, never modified by Apply.
    property bool layoutCanRestore: false
    property bool layoutRosterFrozen: false
    property var layoutCanFit: null
    property var layoutClaimsSnapshot: null
    property var layoutRestoreClaims: null
    function layoutNewRosterFits() {
        return [a,b].every(plug => plug.socketKey ? plug.hasClaim && !!plug.fitted
            : known({point:plug.restSeat}) && plug.layoutParkingFits(plug.restSeat,plug.restAngle));
    }
    function layoutMotionActive() { return a.layoutMoving || b.layoutMoving; }
    function makeVisualRestore(mode, ends) {
        if (!layoutCanRestore || captured || layoutMotionActive() || !sourceScreen) return null;
        if (layoutHasInlineMode ? mode !== "stereo" && mode !== "mono" : mode !== null) return null;
        const plugs = [a,b];
        const changes = [];
        for (let i = 0; i < plugs.length; ++i) {
            const plug = plugs[i], selected = ends[i];
            if (selected.unchanged) continue;
            const end = selected.target;
            if (end.status !== "ready" || end.unplaced) return null;
            if (end.socket) {
                if (layoutCanFit?.(end.socket, plug.headId) !== true) return null;
            } else {
                const tip = Qt.point(end.x,end.y);
                if (!known({point:tip}) || !Number.isFinite(end.angle)
                        || !plug.layoutParkingFits(tip,end.angle)) return null;
            }
            changes.push({plug,end,before:plug.layoutCheckpoint()});
        }
        const beforeMode = channelMode;
        const claimState = layoutClaimsSnapshot?.();
        return {
            commit: () => {
                if (lead.captured || lead.layoutMotionActive()) return false;
                for (const change of changes) {
                    if (!change.plug.installVisualLayout(change.end)) return false;
                }
                if (lead.layoutHasInlineMode) lead.channelMode = mode;
                return true;
            },
            rollback: () => {
                if (claimState) lead.layoutRestoreClaims?.(claimState);
                for (const change of changes) change.plug.restoreVisualCheckpoint(change.before);
                lead.channelMode = beforeMode;
            }
        };
    }
    required property real hardwareScale
    readonly property real scaleFactor: Math.max(minimumScale, hardwareScale)
    function releaseKnownSeat(head, socket) {
        const plug = head === firstId ? a : head === secondId ? b : null;
        if (!plug || captured || plug.socketKey !== socket || !plug.hasClaim) return false;
        return plug.parkKnownSeat();
    }
    // Opt-in, one visual stock cord only. Other outputs never own capture,
    // socket claims or parked state. They project this surface's paint.
    readonly property bool previewAcrossOutputs: cordId === "stock-receiver-emp"
        && Quickshell.env("POST_APOLLO_EXPERIMENT_CORD_OUTPUTS") === "1"
    readonly property var previewOutputs: previewAcrossOutputs
        ? Quickshell.screens.filter(target => !!OutputProjection.frame(sourceScreen,target)) : []
    function handIsOnOtherOutput(hand) {
        return hand && previewOutputs.some(target => {
            const box = OutputProjection.frame(sourceScreen,target);
            return box && hand.x >= box.x && hand.y >= box.y
                && hand.x < box.x+box.width && hand.y < box.y+box.height;
        });
    }
    Variants {
        model: lead.previewOutputs
        MediaDeckCordOutputPreview {
            required property var modelData
            sourceOutput: lead.sourceScreen
            targetOutput: modelData
            held: lead.captured?.pulled ? lead.captured : null
            route: lead.route
            art: lead.plugArt
            connectorScale: lead.presentedFrame?.first.scale ?? lead.scaleFactor
            cordsVisible: lead.cordsVisible
            heldEnd: a.pulled ? 1 : b.pulled ? -1 : 0
        }
    }
    property Item captured: null
    property bool cordsVisible: true
    readonly property bool paintHeads: cordsVisible || !!captured
    readonly property var factoryLauncher: {
        if (!allowFactoryWithoutContact || !initialSocket || !sourceScreen) return null;
        const row = portPolicy?.row(initialSocket);
        // Source rows are output-filtered, and only the owning stock head can
        // use the closed mouth before a real socket has ever been painted.
        return Cord.closedLauncherContact(row?.launcherFace, sourceScreen, sourceScreen,
            portPolicy?.owns(initialSocket, a.headId) === true, null, true, false);
    }
    function known(end) {
        const p = end?.point;
        return p && p.x >= 0 && p.y >= 0 && p.x < outputWidth && p.y < outputHeight;
    }
    screen: sourceScreen
    visible: !stockDenied && !!sourceScreen && paintHeads && (a.visible || b.visible || (cordsVisible && !!route))
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    focusable: false
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {
        HeadRegion { head: a }
        HeadRegion { head: b }
        Region {
            readonly property rect box: modeSwitch.pointerBounds
            x: Math.floor(box.x); y: Math.floor(box.y)
            width: Math.ceil(box.width); height: Math.ceil(box.height)
            intersection: Intersection.Combine
        }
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
    // The render commit is disposable; it never grants capture or a socket.
    function routeKey(first, second, tension) {
        return first && second && paintHeads
            && (a.visible || b.visible || (known(first) && known(second)))
            ? [first.point.x,first.point.y,first.axis.x,first.axis.y,
               second.point.x,second.point.y,second.axis.x,second.axis.y,tension].join("|")
            : "";
    }
    readonly property string paintPoseKey: routeKey(a.cordEnd,b.cordEnd,Math.min(a.tension,b.tension))
    property var presentedFrame: null
    onPaintPoseKeyChanged: Qt.callLater(rebuildPaintRoute)
    function rebuildPaintRoute() {
        // Sample each art frame once, and build the rope from those same
        // samples (or the real case retreat for an unpainted head).
        const first = a.headFrame, second = b.headFrame;
        const aEnd = a.endForFrame(first), bEnd = b.endForFrame(second);
        const tension = Math.min(a.tension,b.tension);
        const key = routeKey(aEnd,bEnd,tension);
        const path = !key ? null : key === presentedFrame?.key ? presentedFrame.route
            : Cord.solve(aEnd.point,aEnd.axis,bEnd.point,bEnd.axis,
                Cord.cordTension(aEnd.point,bEnd.point,tension));
        presentedFrame = {key, first, second, route: path};
    }
    readonly property var route: paintPoseKey ? presentedFrame?.route ?? null : null
    MediaDeckRubberLead {
        objectName: lead.ropeName
        cordsVisible: lead.cordsVisible
        z: -1
        readonly property var crop: Cord.bounds(lead.route, 5)
        x: crop.x; y: crop.y; width: crop.width; height: crop.height
        run: Cord.svg(lead.route,x,y)
        startScale: lead.presentedFrame?.first.scale ?? lead.scaleFactor; endScale: startScale
        heldEnd: a.pulled ? 1 : b.pulled ? -1 : 0
        traceMagenta: cordTrace.running || (lead.traceRequested && a.hasClaim && b.hasClaim)
        hiddenByCase: !a.pulled && !b.pulled && a.hasClaim && b.hasClaim && lead.routeOccluder.width > 0
            ? Qt.rect(lead.routeOccluder.x - x, lead.routeOccluder.y - y,
                lead.routeOccluder.width, lead.routeOccluder.height) : Qt.rect(0, 0, 0, 0)
        hiddenCaseCorner: lead.routeOccluderCorner
    }
    MediaDeckInlineMode {
        id: modeSwitch
        objectName: lead.switchName
        route: lead.route
        exposed: lead.inlineSwitchEnabled && lead.cordsVisible && !lead.captured
            && a.visible && b.visible
        occluder: lead.switchOccluder
        outputSize: Qt.size(lead.outputWidth, lead.outputHeight)
        channelMode: lead.channelMode
        onSwitchRequested: mode => lead.channelMode = mode
    }
    Plug { id: a; objectName: lead.firstName
        socketKey: lead.initialSocket; isFirst: true; looseHome: lead.initialA }
    Plug { id: b; objectName: lead.secondName; socketKey: lead.secondInitialSocket; looseHome: lead.initialB }
    component Plug: MediaDeckJackPullArea {
        id: plug
        z: pressed || pulled ? 3 : 0
        readonly property string headId: isFirst ? lead.firstId : lead.secondId
        property var looseHome: null
        property bool isFirst: false
        property string socketKey: ""
        property var lastProbe: null
        property var lastHand: null
        property bool sweptContact: false
        property bool launcherPickup: false
        property var pickupContact: null
        property var evidenceAtPickup: null
        MediaDeckCordGrip {
            id: grip
            outputClip: Qt.rect(2, 2, Math.max(0,lead.outputWidth-4), Math.max(0,lead.outputHeight-4))
            sleeveSpan: plug.sleeveWidth
            sleeveLength: plug.sleeveLength
            forwardPin: lead.artPivot === 0 ? 8*lead.scaleFactor : 0
        }
        function pointerOnOutput(p) {
            return p && p.x >= 0 && p.y >= 0 && p.x < lead.outputWidth && p.y < lead.outputHeight;
        }
        readonly property bool parked: !!grip.parkedOn(headId, lead.sourceScreen)
        property var lastCoveredEnd: null
        readonly property bool hasClaim: !!socketKey && lead.portPolicy?.owns(socketKey, headId) === true
        function socketAngle(row) { return row?.angle ?? (isFirst ? lead.firstLooseAngle : lead.secondLooseAngle); }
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
            const row = lead.portPolicy?.row(socketKey);
            const face = row?.launcherFace ?? lead.coveredLauncherFor?.(socketKey, headId) ?? null;
            const mate = isFirst ? b.coveredEvidence : a.coveredEvidence;
            const evidence = mate?.point ?? (isFirst ? b.restSeat : a.restSeat);
            if (lead.launcherPreference)
                return Cord.launcherMouth(face, evidence, lead.sourceScreen, lead.launcherPreference);
            return Cord.closedLauncherContact(face, coveredEvidence.screen, lead.sourceScreen,
                true, evidence, lead.cordsVisible, grip.active);
        }
        // A closed owner contributes only its actual launcher mouth. Do not
        // render or expose the seated sleeve past that border.
        // A host that is visibly covering a real, claimed socket may
        // identify its real case edge immediately. This is strictly a
        // paint contact: closed pickup still requires observed metal.
        readonly property var declaredCover: hasClaim && !fitted
            ? lead.portPolicy?.row(socketKey)?.coveredContact ?? null : null
        readonly property var closedCordEnd: launcherMouth
            ? {point: launcherMouth.point, axis: launcherMouth.outward}
            : lead.known(declaredCover) ? declaredCover : coveredEvidence
        readonly property bool launcherHandle: lead.allowCoveredPickup && !!launcherMouth && !!coveredEvidence
            && !fitted && hasClaim
        readonly property real launcherAngle: launcherMouth?.outward.y < 0 ? 180 : 0
        readonly property point launcherSeat: launcherHandle
            ? Qt.point(launcherMouth.point.x, launcherMouth.point.y - launcherMouth.outward.y * 5)
            : Qt.point(-1,-1)
        function endForFrame(frame) {
            return grip.endpoint(visible && (!launcherHandle || pulled),
                {point: frame.junction, axis: frame.axis},
                lead.portPolicy?.retreated(headId) ?? closedCordEnd);
        }
        readonly property var cordEnd: endForFrame(headFrame)
        property point reelFrom
        property point reelTo
        property real reelProgress: 0
        onReelProgressChanged: if (parked && !grip.active) {
            grip.park({key:headId, screen:lead.sourceScreen, angle:grip.parkedPose.angle,
                tip:Qt.point(reelFrom.x + (reelTo.x - reelFrom.x) * reelProgress,
                    reelFrom.y + (reelTo.y - reelFrom.y) * reelProgress)});
        }
        NumberAnimation {
            id: reelMotion
            target: plug; property: "reelProgress"; from: 0; to: 1
            duration: 130; easing.type: Easing.OutCubic
        }
        readonly property bool layoutMoving: grip.active || reelMotion.running || pressed
        function layoutParkingFits(point, angle) {
            const box = grip.bounds(point, angle, sleeveWidth, sleeveLength);
            return box.x >= 0 && box.y >= 0 && box.x + box.width <= lead.outputWidth
                && box.y + box.height <= lead.outputHeight;
        }
        function layoutCheckpoint() {
            return {key:socketKey, park:grip.parkedOn(headId,lead.sourceScreen), covered:lastCoveredEnd};
        }
        function restoreVisualCheckpoint(before) {
            socketKey = before.key;
            if (before.park) grip.park(before.park);
            else grip.clearParking();
            lastCoveredEnd = before.covered;
        }
        function installVisualLayout(end) {
            if (end.socket) {
                if (lead.layoutCanFit?.(end.socket,headId) !== true) return false;
                if (lead.portPolicy.commit(end.socket,headId,null) !== end.socket) return false;
                socketKey = end.socket;
                grip.clearParking();
                rememberFitted();
                return hasClaim && !!fitted;
            }
            const position = Qt.point(end.x,end.y);
            if (!layoutParkingFits(position,end.angle)) return false;
            lead.portPolicy.release(headId);
            socketKey = "";
            return grip.park({key:headId,screen:lead.sourceScreen,tip:position,angle:end.angle});
        }
        function parkKnownSeat() {
            const known = fitted || launcherHandle ? restSeat : coveredEvidence?.point;
            if (!known || !lead.known({point:known})) return false;
            const angle = restAngle;
            const axis = steering.normal(angle);
            const tip = Qt.point(Math.max(8,Math.min(lead.outputWidth - 8,known.x + axis.x*14)),
                Math.max(8,Math.min(lead.outputHeight - 8,known.y + axis.y*14)));
            lead.portPolicy?.release(headId);
            socketKey = "";
            return grip.park({key:headId, screen:lead.sourceScreen, angle, tip});
        }
        function reelNear(point) {
            if (!parked || grip.active) return;
            reelMotion.stop();
            reelFrom = restSeat;
            const across = Math.max(sleeveWidth, Math.min(lead.outputWidth - sleeveWidth, point.x));
            const down = Math.max(sleeveWidth, Math.min(lead.outputHeight - sleeveWidth, point.y));
            reelTo = Qt.point(across,down);
            reelMotion.restart();
        }
        readonly property var fitted: lead.portPolicy?.seated(socketKey, headId) ?? null
        readonly property var initial: lead.portPolicy?.firstOpen(lead.initialSocket) ?? null
        readonly property var factoryLooseMouth: !isFirst ? lead.factoryLauncher : null
        readonly property var closedLooseOrigin: !isFirst ? lead.defaultLooseLauncher?.a : null
        onFactoryLooseMouthChanged: rememberLooseHome()
        onClosedLooseOriginChanged: rememberLooseHome()
        property var savedLoosePose: null
        function rememberLooseHome() {
            const origin = factoryLooseMouth?.point ?? initial?.seat ?? closedLooseOrigin;
            if (!looseHome && !savedLoosePose && origin && !socketKey && !parked && !grip.active)
                savedLoosePose = Cord.looseHang(origin, lead.sourceScreen, sleeveLength, sleeveWidth);
        }
        onInitialChanged: rememberLooseHome()
        readonly property point restSeat: fitted?.seat ?? (launcherHandle ? launcherSeat : parked ? grip.parkedPose.tip
            : looseHome ?? (savedLoosePose ? Qt.point(savedLoosePose.tip.x,savedLoosePose.tip.y) : Qt.point(-1,-1)))
        readonly property real restAngle: launcherHandle ? launcherAngle : !fitted && parked ? grip.parkedPose.angle
            : !fitted && !looseHome && savedLoosePose ? savedLoosePose.angle : socketAngle(fitted)
        // Paint the approaching plug separately from the exact fit kept
        // by the grip. The pin remains out until the user releases it.
        property var insertionGuide: null
        property real insertionBlend: 0
        readonly property point seat: !pulled ? restSeat : lead.handIsOnOtherOutput(lastRawHand) && lastHand
            ? steering.tipForNeck(lastHand, grip.angle, reliefJoin)
            : insertionGuide ? pilotSeat(insertionGuide) : grip.tip
        readonly property real drawAngle: pulled ? (insertionGuide ? grip.drawAngle : grip.angle) : restAngle
        function pilotSeat(guide) {
            const axis = steering.normal(guide.angle);
            const pilot = Qt.point(guide.seat.x + axis.x * guide.previewStandOff,
                                   guide.seat.y + axis.y * guide.previewStandOff);
            const free = grip.constrainFreeTip(steering.tipForNeck(lastHand, grip.drawAngle, reliefJoin),
                                              grip.drawAngle);
            return Qt.point(free.x + (pilot.x - free.x) * insertionBlend,
                            free.y + (pilot.y - free.y) * insertionBlend);
        }
        // Join a few painted pixels inside the overmold; rotating head and
        // rope use one transformed tip/axis instead of disconnected offsets.
        readonly property real sleeveWidth: lead.headWidth * lead.scaleFactor
        readonly property real sleeveLength: lead.headLength * lead.scaleFactor
        readonly property real reliefJoin: lead.pointerDepth * lead.scaleFactor
        // Same five-unit painted overlap as the analog barrel, independently
        // of pointer depth and the exact typed insertion point.
        readonly property real paintedCordJoin: lead.drawDepth * lead.scaleFactor
        // One material frame for the rigid head, rear pickup, and flexible
        // rope. The physical socket tip stays separate from the paint inset.
        readonly property var headFrame: {
            const angle = drawAngle;
            const tangent = steering.normal(angle);
            const scale = lead.scaleFactor;
            const inset = contacting ? lead.seatedArtInset * scale : 0;
            const depth = paintedCordJoin;
            const front = Qt.point(seat.x - tangent.x * inset, seat.y - tangent.y * inset);
            return {
                front, axis: tangent, angle: angle + lead.artAngleOffset, seated: contacting, scale, depth,
                span: sleeveWidth, length: sleeveLength, pivot: sleeveLength * lead.artPivot,
                junction: Qt.point(front.x + tangent.x * depth,
                                   front.y + tangent.y * depth)
            };
        }
        readonly property var presentedHeadFrame: (isFirst ? lead.presentedFrame?.first
            : lead.presentedFrame?.second) ?? headFrame
        onHeadFrameChanged: if (visible) Qt.callLater(lead.rebuildPaintRoute)
        onVisibleChanged: if (visible) Qt.callLater(lead.rebuildPaintRoute)
        readonly property point axis: headFrame.axis
        readonly property point tail: headFrame.junction
        readonly property bool contacting: pulled ? !!grip.candidate && !insertionGuide : !!fitted
        property real previewTension: 0
        readonly property real tension: pulled ? previewTension : fitted ? 1 : 0 || launcherHandle
        // The Qt/Wayland box follows the rotated parked barrel and stays
        // anchored to the original pickup frame while Qt owns the drag.
        readonly property point hitTip: grip.context?.tip ?? restSeat
        readonly property real hitAngle: grip.context?.angle ?? drawAngle
        readonly property rect hitBox: grip.bounds(hitTip, hitAngle, sleeveWidth, sleeveLength)
        x: hitBox.x
        y: hitBox.y
        width: hitBox.width
        height: hitBox.height
        visible: lead.paintHeads && (grip.active || (pickedOrPaintable && (!socketKey || !!fitted || launcherHandle)))
        readonly property bool pickedOrPaintable: pulled || (parked || launcherHandle || !!looseHome || !!savedLoosePose || !!fitted)
            && x+width>0 && x<lead.outputWidth && y+height>0 && y<lead.outputHeight
        enabled: visible
        pickupAllowed: lead.cordsVisible && !lead.layoutRosterFrozen && lead.captured===null && !lead.portPolicy?.busy()
        pickerAvailable: isFirst && lead.firstOutputPicker && fitted?.key === lead.initialSocket
        cordMiddleAvailable: lead.middleAvailable(plug, isFirst ? b : a)
        onPickOutput: lead.pickFirstOutput()
        onCordMiddleClicked: lead.middleAction(plug, isFirst ? b : a)
        pointerSpace: lead
        Accessible.role: pickerAvailable ? Accessible.Button : Accessible.Graphic
        activeFocusOnTab: enabled && pickerAvailable
        Accessible.onPressAction: if (pickerAvailable && enabled) lead.pickFirstOutput()
        Keys.onReturnPressed: if (pickerAvailable && enabled) lead.pickFirstOutput()
        Keys.onEnterPressed: if (pickerAvailable && enabled) lead.pickFirstOutput()
        Keys.onSpacePressed: if (pickerAvailable && enabled) lead.pickFirstOutput()
        Accessible.name: (isFirst ? lead.firstAccessibilityLabel : lead.secondAccessibilityLabel)
            || lead.endpointLabel + " " + (isFirst ? "one" : "two")
        property point grabNeckOffset
        property var lastRawHand: null
        onPullArmed: {
            reelMotion.stop();
            cordTrace.stop();
            previewTension = 0;
            launcherPickup = launcherHandle;
            pickupContact = launcherHandle ? launcherMouth : null;
            evidenceAtPickup = lead.pickupEvidence?.(headId) ?? null;
            if (!grip.begin({key:headId, screen:lead.sourceScreen, origin:pullOrigin,
                    tip:restSeat, angle:drawAngle}, steering)) return;
            // Remember the material cord junction before moving either art
            // or hit geometry. That same junction follows the hand as it turns.
            const junction = presentedHeadFrame.junction;
            grabNeckOffset = Qt.point(junction.x-pullOrigin.x, junction.y-pullOrigin.y);
            lastRawHand = null;
            insertionGuide = null;
            insertionBlend = 0;
            lastProbe = null;
            lastHand = null;
            sweptContact = false;
            lead.captured = plug;
            lead.portPolicy?.setActive(headId, true);
        }
        onPullMoved: delta => {
            if (!grip.context || grip.context.screen !== lead.sourceScreen) return;
            lead.cableHeadMoved(headId, evidenceAtPickup);
            const rawHand = Qt.point(pullOrigin.x+delta.x, pullOrigin.y+delta.y);
            const point = Qt.point(rawHand.x+grabNeckOffset.x, rawHand.y+grabNeckOffset.y);
            const state = grip.sample(delta, point, {depth:reliefJoin, canFit:false});
            const probe = state.contact;
            const inOutput = pointerOnOutput(rawHand);
            const approach = inOutput ? (lead.portPolicy?.homeNeck?.(point, headId, 26)
                ?? lead.portPolicy?.nearest(probe, headId, 26) ?? null) : null;
            const direct = inOutput ? (lead.portPolicy?.homeNeck?.(point, headId, 13)
                ?? lead.portPolicy?.nearest(probe, headId, 13) ?? null) : null;
            const motion = lastHand ? Qt.point(point.x - lastHand.x, point.y - lastHand.y) : null;
            const swept = !direct && approach && lastProbe && motion
                ? lead.portPolicy?.swept?.(headId, approach.key, lastProbe, probe, motion,
                    sweptContact ? grip.candidate?.id : null) : null;
            const magnet = direct ?? swept;
            const candidate = magnet ? {id:magnet.key, angle:socketAngle(magnet)} : null;
            previewTension = magnet ? 1 : approach
                ? Cord.snapTension(Math.hypot(probe.x-approach.seat.x,probe.y-approach.seat.y)) : 0;
            sweptContact = !!swept;
            lastProbe = probe;
            lastHand = point;
            lastRawHand = rawHand;
            const guide = magnet ?? approach;
            // Start easing outside the commit magnet, rather than waiting
            // for its 13px cutoff to exchange the whole visual pose at once.
            if (guide?.previewStandOff > 0) {
                const distance = Math.hypot(probe.x - guide.seat.x, probe.y - guide.seat.y);
                const t = Math.max(0, Math.min(1, (24 - distance) / 15));
                insertionBlend = t * t * (3 - 2 * t);
                insertionGuide = guide;
            } else {
                insertionGuide = null;
                insertionBlend = 0;
            }
            grip.aim({point,
                depth:reliefJoin, seatTip:magnet?.seat ?? null,
                angle:approach ? socketAngle(approach) : state.angle, candidate});
        }
        onPullEnded: (_position,dropped) => {
            const pilot = insertionGuide && lastHand
                ? {tip:grip.constrainFreeTip(pilotSeat(insertionGuide), grip.drawAngle), angle:grip.drawAngle} : null;
            let release = grip.finish(headId, lead.sourceScreen, dropped);
            // The last input frame may still show a valid magnet when the
            // actual release arrives outside. Park; never attach off-output.
            if (release && !pointerOnOutput(_position))
                release = Object.assign({}, release, {
                    tip:grip.constrainFreeTip(release.tip, release.angle), candidate:null
                });
            const returnsToLauncher = pickupContact && !release?.candidate
                && Cord.returnedToLauncher(_position, pickupContact);
            pickupContact = null;
            // A rejected drop remains where the held artwork was drawn,
            // not where the exact but uncommitted seated pose would have been.
            insertionGuide = null;
            insertionBlend = 0;
            previewTension = 0;
            let commitDrop = !!release && !returnsToLauncher;
            if (commitDrop && lead.allowDrop)
                commitDrop = lead.allowDrop(headId, release.candidate?.id ?? "", evidenceAtPickup) === true;
            const pickup = evidenceAtPickup;
            evidenceAtPickup = null;
            if (commitDrop) {
                grip.settle(release, {place: pose => grip.park(pilot
                    ? Object.assign({}, pose, pilot) : pose), commit: candidate => {
                    const retained = !sweptContact || (lastRawHand
                        && Math.hypot(_position.x - lastRawHand.x, _position.y - lastRawHand.y) <= 8);
                    socketKey = lead.portPolicy?.commit(retained ? candidate?.id ?? "" : "",
                        headId, _position) ?? "";
                    return !!socketKey;
                }});
                rememberFitted();
            }
            if (lead.captured===plug) lead.captured=null;
            lead.portPolicy?.setActive(headId, false);
            if (commitDrop) lead.cableHeadReleased(headId, socketKey, launcherPickup, pickup);
        }
        MediaDeckApolloSongHead {
            readonly property var endpoint: plug
            frame: plug.presentedHeadFrame
            localOrigin: Qt.point(plug.x, plug.y)
            pinSeated: !!frame?.seated
            gripPressed: plug.pressed
            gripHovered: plug.containsMouse
            mateInHand: plug.hasClaim && !plug.pulled && (plug.isFirst ? b.pulled : a.pulled)
                || cordTrace.running
            sourceComponent: lead.plugArt
        }
    }
}
