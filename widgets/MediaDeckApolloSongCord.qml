import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "MediaDeckCordGeometry.js" as Cord
import "MediaDeckElevationLighting.js" as Lighting
import "MediaDeckCordOutputProjection.js" as OutputProjection
import "MediaDeckCordNativeFrame.js" as NativeFrame
import "ApolloSongCordBodyWave.js" as BodyWave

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
    property Component firstPlugArt: null
    property string ropeName: "apolloSongCord"
    property color rubberEdge: "#16051F"
    property color rubberLight: "#432354"
    property var rubberRoundJacket: null
    property string endpointLabel: "ApolloSong plug"
    property string firstAccessibilityLabel: ""
    property string secondAccessibilityLabel: ""
    property var firstHeadClickAction: null
    property var firstHeadMiddleAction: null
    property string firstId: cordId + ":a"
    property string secondId: cordId + ":b"
    property string firstName: firstId
    property string secondName: secondId
    property string switchName: cordId + "PatchCordChannelMode"
    property real headWidth: 27
    property real firstHeadWidth: headWidth
    property real headLength: 62
    property real firstHeadLength: headLength
    readonly property real pointerDepth: drawDepth
    property real drawDepth: headLength - 5
    property real firstDrawDepth: drawDepth
    property real artPivot: 1
    property real artAngleOffset: -180
    // Optional material overlap behind the metal collar; not a seat offset.
    property real seatedArtInset: 0
    property var previewRubberShield: null // Optional transparent plug art, in model pixels.
    property real firstLooseAngle: 180
    property real secondLooseAngle: 180
    property real minimumScale: .6
    property bool inlineSwitchEnabled: false
    property string channelMode: "stereo"
    readonly property string effectiveChannelMode: inlineAdapterKind && adapterRegistered
        ? inlineAdapterReceipt?.mode ?? (inlineAdapterReceipt ? channelMode : "stereo") : channelMode
    property string inlineMode: effectiveChannelMode
    property string inlineLeadingMode: "stereo"
    property string inlineTrailingMode: "mono"
    property string inlineLeadingLabel: "ST"
    property string inlineTrailingLabel: "MONO"
    property string inlineSwitchLabel: "Cord mono"
    property string inlineSwitchLockedReason: ""
    property bool inlineSwitchChooseByPosition: false
    // A direction mismatch is feedback only, never a seat or route grant.
    property var inlineRejectMode: mode => false
    readonly property bool directionFault: portPolicy?.directionConflict?.() === true
    readonly property bool clipDirectionFault: modeSwitch.directionRejected || directionSwitch.directionRejected
    property bool inlineSwitchInteractive: true
    property var inlineSwitchAction: mode=>lead.channelMode=mode
    // A typed inline berth is a physical capability, never connector or
    // stream authority. The one shared receipt can move between these berths.
    property string inlineAdapterKind: layoutConnector === "analog" ? "analog-mode" : ""
    property bool seedInlineAdapter: inlineAdapterKind !== "analog-mode" || layoutHasInlineMode || inlineSwitchEnabled // legacy explicit switch
    property bool adapterRegistered: false
    property bool directionAdapterEnabled: layoutConnector === "analog"
    property bool directionAdapterRegistered: false
    property string directionMode: "in"
    property bool directionInteractive: !(a.hasClaim && b.hasClaim)
    property var directionModeAllowed: mode => true
    readonly property var directionReceipt: directionAdapterRegistered
        ? ApolloSongInlineAdapterCustody.installed(directionSlot) : null
    readonly property bool directionInstalled: !!directionReceipt
    readonly property bool directionCarried: ApolloSongInlineAdapterCustody.held?.part.kind === "analog-direction"
    readonly property bool directionExposed: directionAdapterEnabled && (directionInstalled || directionCarried)
    readonly property bool channelExposed: (inlineSwitchEnabled || (adapterRegistered && layoutConnector === "analog"
        && !seedInlineAdapter)) && (!adapterRegistered || inlineAdapterInstalled
        || ApolloSongInlineAdapterCustody.held?.part.kind === inlineAdapterKind)
    readonly property QtObject directionAdapterSlot: directionSlot
    QtObject {
        id: directionSlot
        readonly property string cordId: lead.cordId + ":direction"
        readonly property string inlineAdapterKind: "analog-direction"
        readonly property bool seedInlineAdapter: false
        readonly property var sourceScreen: lead.sourceScreen
        readonly property string inlineMode: lead.directionMode
        readonly property bool canReturnInlineAdapter: lead.directionInteractive && !lead.captured
            && !lead.layoutRosterFrozen && !lead.portPolicy?.busy() && !(a.hasClaim && b.hasClaim)
        readonly property bool canChangeInlineAdapter: canReturnInlineAdapter && directionSwitch.visible
            && (!lead.workspaceManaged || lead.workspaceWorking)
        readonly property rect inlineAdapterBerth: directionSwitch.visible ? directionSwitch.pointerBounds : Qt.rect(0,0,0,0)
        function resetInlineAdapterMode() { lead.directionMode = "in"; }
        function applyInlineAdapterMode(mode) { lead.directionMode=mode; }
        function admitsInlineAdapterMode(mode) { return lead.directionModeAllowed(mode); }
    }
    function requestDirectionAdapter() {
        const custody= ApolloSongInlineAdapterCustody;
        if (custody.held) { custody.seat(directionSlot); return; }
        const mount=directionSwitch.mount;
        if (!mount || !sourceScreen?.name) return;
        custody.lift(directionSlot,{output:sourceScreen.name,
            x:Math.max(22,Math.min(outputWidth-22,mount.x)),
            y:Math.max(12,Math.min(outputHeight-12,mount.y+(mount.y+45<outputHeight?40:-40)))});
    }
    function requestDirectionMode(mode) {
        if (!directionInstalled || !directionSlot.canChangeInlineAdapter || !directionModeAllowed(mode)) return;
        if (ApolloSongInlineAdapterCustody.setMode(directionSlot,mode)) directionMode=mode;
    }
    readonly property var inlineAdapterReceipt: adapterRegistered ? ApolloSongInlineAdapterCustody.installed(lead) : null
    readonly property bool inlineAdapterInstalled: !inlineAdapterKind || !adapterRegistered || !!inlineAdapterReceipt
    readonly property bool canReturnInlineAdapter: adapterRegistered && inlineSwitchInteractive
        && !captured && !layoutRosterFrozen && !portPolicy?.busy() && !(a.hasClaim && b.hasClaim)
    readonly property bool canChangeInlineAdapter: canReturnInlineAdapter && channelExposed && modeSwitch.visible
        && (!workspaceManaged || workspaceWorking)
    readonly property rect inlineAdapterBerth: modeSwitch.visible ? Qt.rect(modeSwitch.box.x,modeSwitch.box.y,
        modeSwitch.box.width,modeSwitch.box.height) : Qt.rect(0,0,0,0)
    property var resetInlineAdapterMode: () => lead.channelMode="stereo"
    property var applyInlineAdapterMode: mode => lead.inlineSwitchAction(mode)
    function requestInlineMode(mode) {
        if (!inlineAdapterInstalled || !inlineSwitchInteractive || captured || layoutRosterFrozen || portPolicy?.busy()
                || (mode!==inlineLeadingMode && mode!==inlineTrailingMode)) return;
        inlineSwitchAction(mode);
        if (adapterRegistered) ApolloSongInlineAdapterCustody.setMode(lead,mode);
    }
    function restoreLayoutInlineMode(mode) {
        // Only the existing visual-layout transaction calls this for its
        // analog owner. Do not convert it into interactive route authority.
        if (!layoutHasInlineMode || !layoutAdapterRepresentable()
                || (mode!=="stereo" && mode!=="mono")) return false;
        channelMode=mode;
        if (adapterRegistered) ApolloSongInlineAdapterCustody.setMode(lead,mode);
        return true;
    }
    function requestInlineAdapter() {
        const custody=ApolloSongInlineAdapterCustody;
        if (custody.held) { custody.seat(lead); return; }
        if (!modeSwitch.mount || !sourceScreen?.name) return;
        const x=Math.max(22,Math.min(outputWidth-22,modeSwitch.mount.x));
        const y=Math.max(12,Math.min(outputHeight-12,modeSwitch.mount.y+(modeSwitch.mount.y+45<outputHeight?40:-40)));
        custody.lift(lead,{output:sourceScreen.name,x,y});
    }
    function layoutAdapterRepresentable() {
        return !directionInstalled && (!adapterRegistered || (!layoutHasInlineMode && !inlineAdapterReceipt)
            || inlineAdapterReceipt?.id===cordId+":inline-adapter");
    }
    property string initialSocket: ""
    property string secondInitialSocket: ""
    property bool firstOutputPicker: false
    property bool traceRequested: false
    property bool factoryHangsStraight: false
    // A stock hanger is still part of its factory instrument until a hand
    // actually parks or connects its loose mate. Only that untouched tail
    // may retract under an explicitly covered factory socket.
    property bool tuckUntouchedFactoryTail: false
    readonly property bool factoryTailTucked: tuckUntouchedFactoryTail && !captured
        && !!initialSocket && a.socketKey===initialSocket && a.hasClaim && !a.fitted
        && !b.socketKey && !b.parked && !b.looseHome && !b.pulled
    // Legacy connector bindings are accepted but do not expose a closed seat.
    property bool allowCoveredPickup: false
    property var coveredLauncherFor: null
    property rect routeOccluder: Qt.rect(0, 0, 0, 0)
    property rect routeAperture: Qt.rect(0, 0, 0, 0)
    property var paintOccluders: []
    property var shadowCasters: []
    property real routeOccluderCorner: 0
    signal pickFirstOutput()
    property var pickupEvidence: null
    property var allowDrop: null
    signal cableHeadMoved(string head, var evidence)
    signal cableHeadReleased(string head, string socket, bool launcherPickup, var evidence)
    Timer {
        id: cordTrace
        interval: 760
        property string boundSocket: ""
        property string boundHead: ""
    }
    // Render budget in screen pixels survives ordinary unlatching and drop.
    // Layout files own coordinates. A witnessed covered mouth can bound
    // visible cable reach, but does not grant fitting or socket authority.
    property real retainedLeadLength: 0
    // A deliberate pull beyond the material budget pays out an ordinary lead.
    // Captive leads opt out. The reference is fixed at pickup.
    property bool allowManualPayout: true
    property int freeSlackSide: 0
    onRetainedLeadLengthChanged: if (!retainedLeadLength) freeSlackSide = 0
    // Default stock is established once from the unheld cable. Merely
    // grabbing, towing, or plugging either end does not change its size.
    property real defaultLeadLength: 0
    readonly property real shownLeadLength: captured?.manualPayoutLength
        || retainedLeadLength || defaultLeadLength || captured?.preGrabPaintLength || 0
    function traceHeadAt(socket) {
        if (!cordsVisible || !route || captured || !a.hasClaim || !b.hasClaim || !socket) return "";
        if (a.socketKey === socket && b.socketKey !== socket) return a.headId;
        if (b.socketKey === socket && a.socketKey !== socket) return b.headId;
        return "";
    }
    function traceFittedSocket(socket) {
        const head = traceHeadAt(socket);
        if (!head) return false;
        cordTrace.boundSocket = socket;
        cordTrace.boundHead = head;
        cordTrace.restart();
        return true;
    }
    function clearFittedTrace() {
        if (cordTrace.boundSocket) cordTrace.stop();
    }
    function middleAvailable(own, mate) {
        return cordsVisible && !captured && !layoutRosterFrozen && !portPolicy?.busy()
            && own.visible && !!route;
    }
    function middleTrace(own, mate) {
        if (!middleAvailable(own, mate)) return;
        cordTrace.boundSocket = "";
        cordTrace.boundHead = "";
        cordTrace.restart();
    }
    function middleReel(own, mate) {
        if (!middleAvailable(own, mate) || !mate.visible
                || (own.hasClaim && mate.hasClaim)) return;
        if (own.hasClaim || mate.hasClaim) {
            const anchor = own.hasClaim ? own : mate;
            const loose = own.hasClaim ? mate : own;
            const provision = anchor.sleeveLength + (inlineSwitchEnabled ? Cord.inlineBerthLength : 18);
            const p = Qt.point(anchor.tail.x + anchor.axis.x * provision,
                anchor.tail.y + anchor.axis.y * provision);
            if (loose.reelNear(p)) { retainedLeadLength = 0; defaultLeadLength = 0; }
            return;
        }
        // Coil a floating cable beside the head that was clicked. Both heads
        // stay visible, grabbable and unclaimed; do not activate a socket.
        if (own.socketKey || mate.socketKey) return;
        const across = inlineSwitchEnabled
            ? (own.sleeveWidth+mate.sleeveWidth)/2 + Cord.inlineWidth + 6 : own.sleeveWidth + 12;
        const along = inlineSwitchEnabled
            ? Math.max(own.sleeveLength,mate.sleeveLength) + Cord.inlineWidth + 6 : own.sleeveLength + 12;
        const dx = own.axis.x, dy = own.axis.y;
        for (const offset of [[dy*across,-dx*across],[-dy*across,dx*across],
            [dx*along,dy*along],[-dx*along,-dy*along]]) {
            const p = Qt.point(own.restSeat.x + offset[0], own.restSeat.y + offset[1]);
            if (mate.layoutParkingFits(p, own.restAngle)) {
                if (mate.reelNear(p, own.restAngle)) { retainedLeadLength = 0; defaultLeadLength = 0; }
                return;
            }
        }
    }
    property var initialA: null
    property var initialB: null
    property string launcherPreference: ""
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
        if (inlineAdapterKind) adapterRegistered=ApolloSongInlineAdapterCustody.registerCord(lead);
        if (directionAdapterEnabled) directionAdapterRegistered=ApolloSongInlineAdapterCustody.registerCord(directionSlot);
        if (!desktopParked) LayoutInventory.register(lead);
    }
    onPortPolicyChanged: Qt.callLater(reserveInitialSocket)
    onPolicyRowsChanged: Qt.callLater(reserveInitialSocket)
    Component.onDestruction: {
        ApolloSongCordMotionClock.forget(lead);
        ApolloSongInlineAdapterCustody.unregisterCord(lead);
        ApolloSongInlineAdapterCustody.unregisterCord(directionSlot);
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
    readonly property bool layoutSessionOnlyAttached: [a,b].some(plug=>plug.socketKey && portPolicy?.row(plug.socketKey)?.sessionOnly===true)
    function layoutRecord(factory, output) {
        if (!layoutCatalogued || !output || (!factory && (captured || !layoutAdapterRepresentable()))) return null;
        if (!factory && layoutSessionOnlyAttached) return null;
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
            mode:modeCapable ? (factory ? "stereo" : effectiveChannelMode) : null, output, ends:[aRow,bRow]};
    }
    function layoutSockets(output) {
        if (!output) return [];
        const rows = policyRows ?? [];
        return rows.filter(row => row.sessionOnly!==true && (layoutConnector === "usb-c" ? row.kind === "usb-c" : !!row.id))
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
        if (!layoutCanRestore || captured || layoutMotionActive() || !sourceScreen || !layoutAdapterRepresentable()) return null;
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
        const beforeMode = effectiveChannelMode;
        const claimState = layoutClaimsSnapshot?.();
        return {
            commit: () => {
                if (lead.captured || lead.layoutMotionActive()) return false;
                for (const change of changes) {
                    if (!change.plug.installVisualLayout(change.end)) return false;
                }
                if (lead.layoutHasInlineMode && !lead.restoreLayoutInlineMode(mode)) return false;
                return true;
            },
            rollback: () => {
                if (claimState) lead.layoutRestoreClaims?.(claimState);
                for (const change of changes) change.plug.restoreVisualCheckpoint(change.before);
                if (lead.layoutHasInlineMode) lead.restoreLayoutInlineMode(beforeMode);
            }
        };
    }
    required property real hardwareScale
    readonly property real scaleFactor: Math.max(minimumScale, hardwareScale)
    function ownsOpticalSocketForPaint() {
        return [a,b].some(end=>end.hasClaim && /^optical:/.test(end.socketKey));
    }
    // This prepares one exact complete lead for a compositor proposal.
    // Do not mutate claims, paint timers, the current buffer or the native body.
    function prepareOpticalEthernetFrame(proposal) {
        const job=NativeFrame.request(sourceScreen,proposal);
        if (!job || layoutConnector !== "ethernet" || !cordsVisible || captured
                || desktopParked || layoutMotionActive() || portPolicy?.busy()) return null;
        const movingFirst=a.socketKey === "optical:ethernet";
        const own=movingFirst ? a : b, mate=movingFirst ? b : a;
        if (own.socketKey !== "optical:ethernet" || !own.hasClaim || !own.fitted || !own.paintHead
                || !mate.hasClaim || !mate.fitted || !mate.paintHead || mate.nativeSeat?.host?.nativeFrameOwner
                || /^optical:/.test(mate.socketKey) || !own.nativeSeat) return null;
        // The proposal must originate at the currently measured body, not
        // inferred from cursor displacement or a queued route repaint.
        const owner=own.nativeSeat.host?.nativeFrameOwner;
        const body=owner?.body;
        if (!body || body.output!==job.output || !owner.hasExactOriginOn(sourceScreen)
                || body.x-owner.leftBand-sourceScreen.x!==job.from.x
                || body.y-owner.faceTop-sourceScreen.y!==job.from.y
                || owner.implicitWidth!==job.from.width || owner.implicitHeight!==job.from.height) return null;
        const first=a.livePaintHeadFrame, second=b.livePaintHeadFrame;
        const frame=NativeFrame.compose(job,first,second,movingFirst,shownLeadLength,freeSlackSide);
        return frame ? Object.assign(frame,{cordId,firstId,secondId,
            firstSocket:a.socketKey,secondSocket:b.socketKey}) : null;
    }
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
            art: lead.captured?.isFirst && lead.firstPlugArt ? lead.firstPlugArt : lead.plugArt
            rubberEdge:lead.rubberEdge
            rubberLight:lead.rubberLight
            rubberRoundJacket:lead.rubberRoundJacket
            connectorScale: lead.presentedFrame?.first.scale ?? lead.scaleFactor
            cordsVisible: lead.cordsVisible
            heldEnd: a.pulled ? 1 : b.pulled ? -1 : 0
        }
    }
    // A held RJ45 guide needs to be in front of the socket's panel, not
    // behind its entire housing. Move only paint; keep the grab here.
    readonly property bool overlayInsertionPreview: layoutConnector === "ethernet"
        && !desktopParked && cordsVisible && !!sourceScreen
        && !!captured?.pulled && captured.presentedHeadFrame?.insertionPreview === true
    MediaDeckCordOutputPreview {
        id: ethernetInsertionPreview
        sourceOutput: lead.sourceScreen
        targetOutput: lead.sourceScreen
        sameOutputHeadOverlay: true
        held: lead.overlayInsertionPreview ? lead.captured : null
        route: null  // One welded cable is still painted by the grab owner.
        art: lead.plugArt
        rubberEdge:lead.rubberEdge
        rubberLight:lead.rubberLight
        rubberRoundJacket:lead.rubberRoundJacket
        connectorScale: lead.scaleFactor
        cordsVisible: lead.cordsVisible
        heldEnd: a.pulled ? 1 : b.pulled ? -1 : 0
    }
    property Item captured: null
    property bool cordsVisible: true
    property bool desktopParked: false
    property bool desktopWorkLayer: false
    property bool workspaceManaged: false
    property bool workspaceWorking: false
    readonly property bool workspaceLooseEligible: workspaceManaged && !a.hasClaim && !b.hasClaim
        && !a.socketKey && !b.socketKey
    property QtObject looseLayerState: MediaDeckPortableLayerState {
        eligible: lead.workspaceLooseEligible
        workingMode: lead.workspaceWorking
        grabActive: lead.workspaceManaged && !!lead.captured
        raiseOnAcquire: !lead.desktopParked
        fallbackTier: lead.desktopParked ? "bottom" : lead.desktopWorkLayer && !a.hasClaim && !b.hasClaim ? "overlay" : "top"
    }
    property var desktopPark: null
    property var desktopDrop: null
    function desktopPose() {
        if (captured || layoutRosterFrozen || a.socketKey || b.socketKey || a.hasClaim || b.hasClaim
                || !a.paintHead || !b.paintHead) return null;
        return [a,b].map(end=>({x:end.restSeat.x,y:end.restSeat.y,angle:end.restAngle}));
    }
    readonly property bool paintHeads: cordsVisible || !!captured
    // An exact stock claim and its provider's real same-output launcher
    // may seed paint before the socket has ever been exposed. No grip or fit.
    readonly property var factoryLauncher: factoryHomeMouth(a, initialSocket)
    function factoryHomeMouth(plug, expected) {
        if (!expected || !sourceScreen || plug.socketKey !== expected || !plug.hasClaim || plug.fitted)
            return null;
        const row = portPolicy?.row(expected);
        return Cord.launcherMouth(row?.launcherFace, null, sourceScreen, launcherPreference);
    }
    function known(end) {
        const p = end?.point;
        return p && p.x >= 0 && p.y >= 0 && p.x < outputWidth && p.y < outputHeight;
    }
    screen: sourceScreen
    visible: !stockDenied && !!sourceScreen && paintHeads && (a.paintHead || b.paintHead || (cordsVisible && !!route))
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    focusable: false
    color: "transparent"
    // Let the compositor put true fullscreen above cord paint and input.
    // Match the compositor's existing work tier without changing its order.
    readonly property bool higherWorkPaint: looseLayerState.layer === "overlay"
    WlrLayershell.layer: looseLayerState.layer === "bottom" ? WlrLayer.Bottom
        : looseLayerState.layer === "overlay" ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {
        HeadRegion { head: a }
        HeadRegion { head: b }
        Region {
            readonly property rect box: modeSwitch.pointerBounds
            x: Math.floor(box.x); y: Math.floor(box.y)
            width: Math.ceil(box.x+box.width)-x; height: Math.ceil(box.y+box.height)-y
            intersection: Intersection.Combine
        }
        Region {
            readonly property rect box: directionSwitch.pointerBounds
            x: Math.floor(box.x); y: Math.floor(box.y)
            width: Math.ceil(box.x+box.width)-x; height: Math.ceil(box.y+box.height)-y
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
    // Owner identity is authored by the ports, not inferred from lane bounds.
    readonly property bool insideOneLauncher: !captured && !!a.closedLauncherOwner
        && a.closedLauncherOwner === b.closedLauncherOwner
    // The render commit is disposable; it never grants capture or a socket.
    function paintLayLength(first, second) {
        const fixedA = a.hasClaim && !a.pulled && known(first);
        const fixedB = b.hasClaim && !b.pulled && known(second);
        const lay = Cord.visibleLeadLength(first?.point, second?.point, shownLeadLength,
            fixedA !== fixedB, known(first) && known(second), lead.scaleFactor);
        return (channelExposed || directionExposed) && a.paintHead && b.paintHead
            ? Math.max(channelExposed && directionExposed ? 2*Cord.inlineBerthLength : Cord.inlineBerthLength,lay) : lay;
    }
    function routeKey(first, second, tension) {
        return !insideOneLauncher && !factoryTailTucked && first && second && paintHeads
            && (a.paintHead || b.paintHead || (known(first) && known(second)))
            ? [first.point.x,first.point.y,first.axis.x,first.axis.y,
               second.point.x,second.point.y,second.axis.x,second.axis.y,tension,paintLayLength(first,second)].join("|")
            : "";
    }
    readonly property string paintPoseKey: routeKey(a.cordEnd,b.cordEnd,Math.min(a.tension,b.tension))
    property var presentedFrame: null
    onPaintPoseKeyChanged: Qt.callLater(rebuildPaintRoute)
    function paintDrape(aEnd,bEnd,tension) {
        return Cord.sharedLay(aEnd,bEnd,tension,paintLayLength(aEnd,bEnd),
            outputWidth,outputHeight,freeSlackSide,
            known(aEnd) && known(bEnd)
            && (a.hasClaim && !a.pulled) !== (b.hasClaim && !b.pulled),
            a.hasClaim && !a.pulled ? 1 : b.hasClaim && !b.pulled ? -1 : 0);
    }
    function rebuildPaintRoute() {
        // Sample each art frame once, and build the rope from those same
        // samples (or the real case retreat for an unpainted head).
        const first = a.livePaintHeadFrame, second = b.livePaintHeadFrame;
        const aEnd = a.endForFrame(first), bEnd = b.endForFrame(second);
        const tension = Math.min(a.tension,b.tension);
        const key = routeKey(aEnd,bEnd,tension);
        // Use the same lay for visible plugs and witnessed case retreats.
        // An invisible head changes its endpoint, not the curve solver.
        const path = !key ? null : key === presentedFrame?.key ? presentedFrame.route
            : paintDrape(aEnd,bEnd,tension);
        if (!key) freeSlackSide = 0;
        else if (path?.slackSide) freeSlackSide = path.slackSide;
        presentedFrame = {key, first, second, route: path};
    }
    readonly property var route: paintPoseKey ? presentedFrame?.route ?? null : null
    // The full drape is still coalesced. For a docked seat move, weld the
    // painted Bezier to the same current joint the actual sleeve uses, so
    // a pending layout/route update cannot pull the wire out of the plug.
    readonly property var dockedPaintRoute: {
        const r=route;
        if (!r) return r;
        const firstFrame = a.fitted && !a.pulled && a.paintHead ? a.seatedPaintFrame
            : captured && a.paintHead ? a.headFrame : null;
        const lastFrame = b.fitted && !b.pulled && b.paintHead ? b.seatedPaintFrame
            : captured && b.paintHead ? b.headFrame : null;
        // A covered moving port also contributes a current physical contact.
        // Do not let a deferred route detach from a visible sleeve or retreat.
        const firstContact=firstFrame ? {point:firstFrame.junction,axis:firstFrame.axis}
            : a.hasClaim ? a.cordEnd : null;
        const lastContact=lastFrame ? {point:lastFrame.junction,axis:lastFrame.axis}
            : b.hasClaim ? b.cordEnd : null;
        const first = firstContact?.point ?? null;
        let last = lastContact?.point ?? null;
        if (!first && !last) return r;
        if (first && !last && !captured && factoryHangsStraight && b.floatingEnd
                && !b.parked && !b.looseHome && a.lipPaintDelta) {
            // A factory hanger follows its deck until explicitly parked.
            const start = Cord.routeEndpoint(r, false), end = Cord.routeEndpoint(r, true);
            last = {x:end.x+first.x-start.x, y:end.y+first.y-start.y};
        }
        const welded=Cord.weldMovingEnds(r,first,last,firstContact?.axis,lastContact?.axis);
        // A backward-facing shoulder is the same material when released.
        // Keep its rounded lay at a visible parked end instead of restoring
        // the sharp cubic when capture retires. Unheld loose heads still use
        // their coalesced paint frame, not an uncommitted grip or socket.
        const oneFixed=(a.hasClaim && !a.pulled) !== (b.hasClaim && !b.pulled);
        const settledPair=!captured && a.paintHead && b.paintHead
            && !a.nativeWeldMoving && !b.nativeWeldMoving;
        const start=firstContact ?? (settledPair && presentedFrame?.first
            ? {point:Cord.routeEndpoint(welded,false),axis:presentedFrame.first.axis} : null);
        const end=lastContact ?? (settledPair && presentedFrame?.second
            ? {point:Cord.routeEndpoint(welded,true),axis:presentedFrame.second.axis} : null);
        return (captured || settledPair) && oneFixed && start?.point && end?.point && start.axis && end.axis
            ? Cord.softenReversedShoulder(welded,start,end,outputWidth,outputHeight)
            : welded;
    }
    // Paint the same reserved curve under the rocker, including while
    // the remote head or its host is in motion. Do not change either seat.
    readonly property var selectorPaintRoute: (channelExposed || directionExposed) && a.paintHead && b.paintHead
        ? (dockedPaintRoute
            ? Cord.reserveInlineBerth(dockedPaintRoute,outputWidth,outputHeight,inlineHeadBoxes,switchOccluder)
            : Cord.coincidentInlineBerth(a.cordEnd,b.cordEnd,outputWidth,outputHeight,inlineHeadBoxes,switchOccluder))
        : dockedPaintRoute
    readonly property var inlineHeadBoxes: [
        Cord.inlineHeadBox(a.paintHead ? a.presentedHeadFrame : null),
        Cord.inlineHeadBox(b.paintHead ? b.presentedHeadFrame : null)]
    readonly property bool traceLight: (cordTrace.running && (!cordTrace.boundSocket
            || traceHeadAt(cordTrace.boundSocket) === cordTrace.boundHead))
        || (traceRequested && a.hasClaim && b.hasClaim)
    // A single compositor move owns a single native window. Split only its
    // attached end, leaving the authoritative route and hit islands untouched.
    readonly property var nativeWeld: {
        const atA = a.nativeWeldMoving, atB = b.nativeWeldMoving;
        const welded = selectorPaintRoute;
        if (atA === atB || !welded) return null;
        const cut = Cord.cutNativeWeld(welded, 24, atB)
            ?? Cord.cutNativeWeld(welded, 13, atB) ?? Cord.cutNativeWeld(welded, 6, atB);
        return cut ? {isFirst: atA, local:cut.local, rest:cut.rest} : null;
    }
    // Only complete same-output paint participates. A split/native frame
    // remains the existing exact compositor witness; the wave never owns it.
    readonly property bool bodyWaveEligible: cordsVisible && visible && !!selectorPaintRoute
        && !desktopParked && !layoutRosterFrozen && !previewAcrossOutputs
        && !overlayInsertionPreview && !a.nativeWeldMoving && !b.nativeWeldMoving
    property var bodyWaveState: null
    property var bodyWavePaint: null
    function retireBodyWave() {
        ApolloSongCordMotionClock.forget(lead);
        bodyWaveState=null;
        if (bodyWavePaint!==null) bodyWavePaint=null;
    }
    function queueBodyWave() {
        if (bodyWaveEligible) ApolloSongCordMotionClock.request(lead);
        else retireBodyWave();
    }
    onBodyWaveEligibleChanged: queueBodyWave()
    onSelectorPaintRouteChanged: queueBodyWave()
    function advanceBodyWave(now) {
        if (!bodyWaveEligible) { retireBodyWave(); return false; }
        const route=selectorPaintRoute;
        const next=BodyWave.pose(Cord.routeEndpoint(route,false),Cord.routeEndpoint(route,true));
        bodyWaveState=BodyWave.advance(bodyWaveState,next,now);
        if (bodyWavePaint!==bodyWaveState.paint) bodyWavePaint=bodyWaveState.paint;
        return !!bodyWavePaint;
    }
    MediaDeckRubberLead {
        objectName: lead.ropeName
        cordRubberEdge: lead.rubberEdge
        cordRubberLight: lead.rubberLight
        cordRoundJacket: lead.rubberRoundJacket
        castUnderShadow: true
        shadowElevation: Lighting.elevation(0, lead.higherWorkPaint)
        cordsVisible: lead.cordsVisible
        z: -1
        readonly property var rope: lead.nativeWeld?.rest ?? lead.selectorPaintRoute
        readonly property var crop: Cord.bounds(rope, lead.bodyWaveEligible ? 24 : 9)
        x: crop.x; y: crop.y; width: crop.width; height: crop.height
        run: Cord.svg(rope,x,y)
        panelShadowKey: Lighting.cordShadowKey(lead.shadowCasters,crop,
            !lead.higherWorkPaint && !lead.desktopParked && !lead.nativeWeld)
        bodyWave: lead.bodyWaveEligible ? lead.bodyWavePaint : null
        bodyWaveStock: lead.shownLeadLength
        bodyWaveBounds: ({left:-x,top:-y,right:lead.outputWidth-x,bottom:lead.outputHeight-y})
        bodyWaveBarrel: [modeSwitch.mount,directionSwitch.mount].filter(m=>!!m).map(m=>({x:m.x-x,y:m.y-y}))
        startScale: lead.presentedFrame?.first.scale ?? lead.scaleFactor; endScale: startScale
        heldEnd: a.pulled ? 1 : b.pulled ? -1 : 0
        startGrip: a.paintHead ? a.presentedHeadFrame : null
        endGrip: b.paintHead ? b.presentedHeadFrame : null
        startGlow: a.paintHead ? a.headSeamInk : "transparent"
        endGlow: b.paintHead ? b.headSeamInk : "transparent"
        traceMagenta: lead.traceLight
        readonly property var cover: a.witnessedHostContact ?? b.witnessedHostContact
        readonly property rect occluder: cover?.face ?? (!a.pulled && !b.pulled && a.hasClaim && b.hasClaim
            ? lead.routeOccluder : Qt.rect(0, 0, 0, 0))
        hiddenByCase: Qt.rect(occluder.x-x,occluder.y-y,occluder.width,occluder.height)
        hiddenCaseCorner: cover?.corner ?? lead.routeOccluderCorner
        readonly property rect aperture: cover ? cover.owner?.externalCordAperture
            ?? Qt.rect(0,0,0,0) : lead.routeAperture
        hiddenCaseAperture: Qt.rect(aperture.x-x,aperture.y-y,aperture.width,aperture.height)
        extraPaintSolids: lead.paintOccluders.map(solid => ({
            face: Qt.rect(solid.face.x-x,solid.face.y-y,solid.face.width,solid.face.height),
            corner: solid.corner
        }))
    }
    MediaDeckInlineMode {
        id: modeSwitch
        objectName: lead.switchName
        route: lead.nativeWeld?.rest ?? lead.selectorPaintRoute
        exposed: lead.channelExposed && lead.paintHeads && a.paintHead && b.paintHead
        dragging: !!lead.captured
        interactive: lead.inlineSwitchInteractive && !lead.layoutRosterFrozen && !lead.portPolicy?.busy()
        heads: lead.inlineHeadBoxes
        occluder: lead.switchOccluder
        outputSize: Qt.size(lead.outputWidth, lead.outputHeight)
        channelMode: lead.inlineMode
        leadingMode: lead.inlineLeadingMode
        trailingMode: lead.inlineTrailingMode
        leadingLabel: lead.inlineLeadingLabel
        trailingLabel: lead.inlineTrailingLabel
        switchLabel: lead.inlineSwitchLabel
        lockedReason: lead.inlineSwitchLockedReason
        chooseByPosition: lead.inlineSwitchChooseByPosition
        adapterManaged: lead.adapterRegistered
        adapterInstalled: lead.inlineAdapterInstalled
        adapterHolding: !!ApolloSongInlineAdapterCustody.held
        adapterChangeAllowed: adapterHolding ? ApolloSongInlineAdapterCustody.canSeat(lead)
            : ApolloSongInlineAdapterCustody.canLift(lead)
        rejectsMode: lead.inlineRejectMode
        directionFault: lead.directionFault || !!a.rejectedFit || !!b.rejectedFit
        rejectionEnabled: !lead.layoutRosterFrozen && !lead.portPolicy?.busy()
        onAdapterRequested: lead.requestInlineAdapter()
        onSwitchRequested: mode => lead.requestInlineMode(mode)
    }
    MediaDeckInlineMode {
        id: directionSwitch
        objectName: lead.cordId + "PatchCordDirection"
        route: null
        fixedMount: lead.directionExposed && lead.paintHeads && a.paintHead && b.paintHead
            ? Cord.inlineBerthMount(lead.nativeWeld?.rest ?? lead.selectorPaintRoute,
                lead.outputWidth,lead.outputHeight,
                modeSwitch.visible ? [...lead.inlineHeadBoxes,modeSwitch.box] : lead.inlineHeadBoxes,
                lead.switchOccluder,modeSwitch.visible ? 94 : 44) : null
        exposed: false
        dragging: !!lead.captured
        interactive: directionSlot.canReturnInlineAdapter
        channelMode: lead.directionMode
        leadingMode: "in"; trailingMode: "out"
        leadingLabel: "IN"; trailingLabel: "OUT"
        switchLabel: "Analog cord near end direction"
        chooseByPosition: true
        adapterManaged: lead.directionAdapterRegistered
        adapterInstalled: lead.directionInstalled
        adapterHolding: !!ApolloSongInlineAdapterCustody.held
        adapterChangeAllowed: adapterHolding ? ApolloSongInlineAdapterCustody.canSeat(directionSlot)
            : ApolloSongInlineAdapterCustody.canLift(directionSlot)
        rejectsMode: mode => lead.directionInstalled && !lead.directionModeAllowed(mode)
        directionFault: lead.directionFault || !!a.rejectedFit || !!b.rejectedFit
        rejectionEnabled: !lead.layoutRosterFrozen && !lead.portPolicy?.busy()
        onAdapterRequested: lead.requestDirectionAdapter()
        onSwitchRequested: mode => lead.requestDirectionMode(mode)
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
            // Save only the launcher provider of this exact painted fit.
            // The provider can publish its closed geometry after its row is gone.
            const point = Qt.point(fitted.seat.x + axis.x*2, fitted.seat.y + axis.y*2);
            if (lead.known({point})) lastCoveredEnd = {key:socketKey, screen:lead.sourceScreen,
                coverProvider:fitted.coverProvider ?? null, point, axis};
        }
        onFittedChanged: rememberFitted()
        Component.onCompleted: { rememberFitted(); rememberLooseHome(); }
        readonly property var coveredEvidence: hasClaim && lastCoveredEnd?.key === socketKey
            && lastCoveredEnd.screen === lead.sourceScreen && lead.known(lastCoveredEnd)
            ? lastCoveredEnd : null
        readonly property var witnessedHostContact: {
            if (fitted || !coveredEvidence) return null;
            const cover = coveredEvidence.coverProvider?.cordCoverFor?.(socketKey);
            return Cord.coveredHostContact(cover, lead.sourceScreen, coveredEvidence.point);
        }
        readonly property var witnessedLauncherCover: {
            const cover = coveredEvidence?.coverProvider?.cordLauncherCover;
            return cover?.owner && cover.screen === lead.sourceScreen ? cover : null;
        }
        readonly property var launcherMouth: {
            if (fitted) return null;
            const stockMouth = isFirst ? lead.factoryLauncher
                : lead.factoryHomeMouth(plug, lead.secondInitialSocket);
            if (stockMouth) return stockMouth;
            if (!coveredEvidence) return null;
            const row = lead.portPolicy?.row(socketKey);
            const face = row?.launcherFace ?? lead.coveredLauncherFor?.(socketKey, headId)
                ?? witnessedLauncherCover?.face ?? null;
            const mate = isFirst ? b.coveredEvidence : a.coveredEvidence;
            const evidence = mate?.point ?? (isFirst ? b.restSeat : a.restSeat);
            if (lead.launcherPreference && !witnessedLauncherCover)
                return Cord.launcherMouth(face, evidence, lead.sourceScreen, lead.launcherPreference);
            return Cord.closedLauncherContact(face, coveredEvidence.screen, lead.sourceScreen,
                true, evidence, lead.cordsVisible, grip.active);
        }
        // A closed owner contributes only its actual launcher mouth. Do not
        // render or expose the seated sleeve past that border.
        // A host that is visibly covering a real, claimed socket may
        // identify its real case edge immediately. This is strictly a
        // paint contact: closed pickup still requires observed metal.
        readonly property var closedLauncherOwner: hasClaim && !fitted
            ? witnessedLauncherCover?.owner ?? lead.portPolicy?.row(socketKey)?.launcherOwner ?? null : null
        readonly property var declaredCover: hasClaim && !fitted
            ? lead.portPolicy?.row(socketKey)?.coveredContact ?? null : null
        readonly property var closedCordEnd: launcherMouth
            ? {point: launcherMouth.point, axis: launcherMouth.outward}
            : lead.known(declaredCover) ? declaredCover : coveredEvidence
        function endForFrame(frame) {
            return grip.endpoint(paintHead,
                {point: frame.junction, axis: frame.axis},
                witnessedHostContact ?? lead.portPolicy?.retreated(headId) ?? closedCordEnd);
        }
        readonly property var cordEnd: endForFrame(livePaintHeadFrame)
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
        // A disappearing passive portable host explicitly retires its exact
        // claim. Keep the real existing cable end loose near the last mouth.
        // No generic missing-row inference (a tucked host is not unplugged).
        function retirePortableSocket(key, head, position, angle) {
            if (socketKey!==key || headId!==head || hasClaim || !lead.known({point:position}) || !Number.isFinite(angle)) return false;
            socketKey=""; lastCoveredEnd=null;
            const axis=steering.normal(angle);
            const tip=grip.constrainFreeTip(Qt.point(position.x+axis.x*12,position.y+axis.y*12),angle);
            return grip.park({key:headId,screen:lead.sourceScreen,tip,angle});
        }
        function parkKnownSeat() {
            const known = fitted ? restSeat : coveredEvidence?.point;
            if (!known || !lead.known({point:known})) return false;
            const angle = restAngle;
            const axis = steering.normal(angle);
            const tip = Qt.point(Math.max(8,Math.min(lead.outputWidth - 8,known.x + axis.x*14)),
                Math.max(8,Math.min(lead.outputHeight - 8,known.y + axis.y*14)));
            lead.portPolicy?.release(headId);
            socketKey = "";
            return grip.park({key:headId, screen:lead.sourceScreen, angle, tip});
        }
        function reelNear(point, angle) {
            if (hasClaim || socketKey || grip.active || !paintHead) return;
            reelMotion.stop();
            reelFrom = restSeat;
            // Stock loose previews also need a real pose for the existing reel.
            if (!grip.park({key:headId, screen:lead.sourceScreen, tip:reelFrom,
                    angle:angle ?? restAngle})) return;
            const across = angle !== undefined ? point.x : Math.max(sleeveWidth, Math.min(lead.outputWidth - sleeveWidth, point.x));
            const down = angle !== undefined ? point.y : Math.max(sleeveWidth, Math.min(lead.outputHeight - sleeveWidth, point.y));
            reelTo = Qt.point(across,down);
            reelMotion.restart();
            return true;
        }
        readonly property var fitted: lead.portPolicy?.seated(socketKey, headId) ?? null
        readonly property var initial: lead.portPolicy?.firstOpen(lead.initialSocket) ?? null
        readonly property var factoryLooseMouth: !isFirst ? lead.factoryLauncher : null
        onFactoryLooseMouthChanged: rememberLooseHome()
        property var savedLoosePose: null
        property var savedLooseScreen: null
        readonly property var loosePoseScreen: lead.sourceScreen
        onLoosePoseScreenChanged: rememberLooseHome()
        function rememberLooseHome() {
            if (looseHome || socketKey || parked || grip.active) return;
            if (savedLooseScreen !== loosePoseScreen) {
                savedLoosePose = null;
                savedLooseScreen = loosePoseScreen;
            }
            const metal = initial?.seat;
            const validMetal = lead.known({point: metal}) && (metal.x !== 0 || metal.y !== 0);
            // Launcher evidence is a cold-start fallback only. Once mapped,
            // the physical outlet owns an untouched tail's hanging pose.
            const origin = validMetal ? metal : !savedLoosePose ? factoryLooseMouth?.point : null;
            if (!lead.known({point: origin}) || (origin.x === 0 && origin.y === 0)) return;
            const straight = validMetal && lead.factoryHangsStraight && !isFirst && initial.angle === 0;
            const pose = Cord.looseHang(origin, loosePoseScreen, sleeveLength, sleeveWidth, straight);
            if (pose && (pose.tip.x !== savedLoosePose?.tip.x || pose.tip.y !== savedLoosePose?.tip.y
                        || pose.angle !== savedLoosePose?.angle)) savedLoosePose = pose;
        }
        onInitialChanged: rememberLooseHome()
        readonly property point restSeat: fitted?.seat ?? (parked ? grip.parkedPose.tip
            : looseHome ?? (savedLoosePose ? Qt.point(savedLoosePose.tip.x,savedLoosePose.tip.y) : Qt.point(-1,-1)))
        readonly property real restAngle: !fitted && parked ? grip.parkedPose.angle
            : !fitted && !looseHome && savedLoosePose ? savedLoosePose.angle : socketAngle(fitted)
        property var insertionGuide: null
        // A refused fitting remains a free plug. Only a still-visible,
        // still-incompatible same-family mouth can sustain this witness.
        property string rejectedSocketKey: ""
        readonly property var rejectedFit: rejectedSocketKey
            ? lead.portPolicy?.rejectionFit?.(rejectedSocketKey,headId) ?? null : null
        onRejectedFitChanged: if (!rejectedFit && rejectedSocketKey) rejectedSocketKey=""
        readonly property bool rejectedSignal: !!rejectedFit
            || (hasClaim && !pulled && (lead.directionFault || lead.clipDirectionFault || !!mate.rejectedFit))
        Loader {
            parent: lead.contentItem
            objectName: plug.objectName+"DirectionRejectedSocket"
            readonly property var mouth: plug.rejectedFit ?? (plug.rejectedSignal ? plug.fitted : null)
            readonly property var lip: mouth?.insertionLip ?? mouth?.seat
            active: lead.paintHeads && !!lip && plug.rejectedSignal
            visible: active
            width: Math.max(8,plug.sleeveWidth+6)
            height: Math.max(5,8*lead.scaleFactor)
            x: (lip?.x ?? 0)-width/2
            y: (lip?.y ?? 0)-height/2
            rotation: mouth?.angle ?? 0
            sourceComponent: MediaDeckSocketSeamLight { lamp: Colors.red }
        }
        readonly property point seat: !pulled ? restSeat : lead.handIsOnOtherOutput(lastRawHand) && lastHand
            ? steering.tipForNeck(lastHand, grip.angle, reliefJoin) : grip.tip
        readonly property real drawAngle: pulled ? grip.angle : restAngle
        function clearRejectedInsertion(guide) {
            const lip = guide?.insertionLip;
            if (!lip || !lastHand) return null;
            const angle = grip.drawAngle;
            const axis = steering.normal(guide.angle);
            const free = steering.tipForNeck(lastHand, angle, reliefJoin);
            const dx = free.x - lip.x, dy = free.y - lip.y;
            const across = dx * axis.y - dy * axis.x;
            const axial = dx * axis.x + dy * axis.y;
            const clear = 9 * lead.scaleFactor;
            if (Math.abs(across) > sleeveWidth * .8 || axial >= clear)
                return {tip:grip.constrainFreeTip(free,angle), angle};
            const tip = Qt.point(free.x+(clear-axial)*axis.x, free.y+(clear-axial)*axis.y);
            return {tip:grip.constrainFreeTip(tip,guide.angle), angle:guide.angle};
        }
        // Join a few painted pixels inside the overmold; rotating head and
        // rope use one transformed tip/axis instead of disconnected offsets.
        readonly property real sleeveWidth: (isFirst ? lead.firstHeadWidth : lead.headWidth) * lead.scaleFactor
        readonly property real sleeveLength: (isFirst ? lead.firstHeadLength : lead.headLength) * lead.scaleFactor
        readonly property real reliefJoin: (isFirst ? lead.firstDrawDepth : lead.pointerDepth) * lead.scaleFactor
        // Same five-unit painted overlap as the analog barrel, independently
        // of pointer depth and the exact typed insertion point.
        readonly property real paintedCordJoin: (isFirst ? lead.firstDrawDepth : lead.drawDepth) * lead.scaleFactor
        // One material frame for the rigid head, rear pickup, and flexible
        // rope. The physical socket tip stays separate from the paint inset.
        readonly property var headFrame: {
            const angle = drawAngle;
            const tangent = steering.normal(angle);
            const scale = lead.scaleFactor;
            // Paint only, after an accepted seat: keep the higher held
            // preview, socket position and capture/route state unchanged.
            const committedOverlap = !pulled && fitted ? fitted.extraSeatedOverlap ?? 0 : 0;
            const inset = contacting ? (lead.seatedArtInset + committedOverlap) * scale : 0;
            const depth = paintedCordJoin;
            // Exterior mounted collars have their own visible housing depth.
            // Keep the full pin and move only the held art along that axis;
            // the fit candidate, capture point and settled seat are unchanged.
            const offset = pulled && contacting ? (insertionGuide?.previewOutset ?? 0) * scale : 0;
            const front = Qt.point(seat.x + tangent.x * (offset - inset),
                                   seat.y + tangent.y * (offset - inset));
            return {
                front, axis: tangent, angle: angle + lead.artAngleOffset, seated: !pulled && !!fitted, scale, depth,
                mouthDepth: !pulled && fitted ? Math.max(0,fitted.seatedMouthDepth ?? 0) : 0,
                // A guide aligns the head without visually inserting it.
                // Only an accepted release hides the metal in the socket.
                insertionPreview: pulled && !!insertionGuide,
                previewRubberShield: pulled && insertionGuide ? lead.previewRubberShield : null,
                span: sleeveWidth, length: sleeveLength, pivot: sleeveLength * lead.artPivot,
                junction: Qt.point(front.x + tangent.x * depth,
                                   front.y + tangent.y * depth)
            };
        }
        // A seated sleeve belongs to the real socket's current paint pose.
        // The deferred spline still shares its own coherent sample and only
        // held/loose art follows that sample to stay with the moving rope.
        readonly property var lipPaintDelta: !pulled && fitted && paintHead && !nativeSeat
            && fitted.paintedJointItem && fitted.insertionLip
            ? fitted.paintedJointOwner?.seatedPaintDelta(fitted.paintedJointItem,fitted.insertionLip)
            : null
        function rebaseWeld(frame,dx,dy) {
            return dx || dy ? Object.assign({},frame,{
                front: Qt.point(frame.front.x+dx,frame.front.y+dy),
                junction: Qt.point(frame.junction.x+dx,frame.junction.y+dy)
            }) : frame;
        }
        readonly property var seatedPaintFrame: lipPaintDelta
            ? rebaseWeld(headFrame,lipPaintDelta.x,lipPaintDelta.y) : headFrame
        // Exactly the same frame feeds the mounted plug and the rope key.
        readonly property var livePaintHeadFrame: !pulled && fitted ? seatedPaintFrame : headFrame
        readonly property var presentedHeadFrame: {
            if (!pulled && fitted) return livePaintHeadFrame;
            if (lead.captured) return headFrame;
            const frame=(isFirst ? lead.presentedFrame?.first : lead.presentedFrame?.second) ?? headFrame;
            const adjusted=!isFirst && lead.factoryHangsStraight && floatingEnd && !parked && !looseHome
                && !lead.captured && a.lipPaintDelta && lead.dockedPaintRoute && lead.route;
            if (!adjusted) return frame;
            const moved = Cord.routeEndpoint(lead.dockedPaintRoute, true);
            const old = Cord.routeEndpoint(lead.route, true);
            return rebaseWeld(frame,moved.x-old.x,moved.y-old.y);
        }
        onHeadFrameChanged: if (paintHead) Qt.callLater(lead.rebuildPaintRoute)
        onVisibleChanged: if (visible) Qt.callLater(lead.rebuildPaintRoute)
        readonly property var nativeSeat: hasClaim && !pulled && paintHead ? fitted?.nativeHeadSeat : null
        readonly property var nativeHeadFrame: {
            // A seat, its global fit and its rendered head can retire on
            // different binding turns. Never convert a stale/null point;
            // until all three agree, the existing output paint owns the head.
            const seat = nativeSeat;
            const frame = headFrame;
            const fit = fitted;
            const point = seat?.point;
            const front = frame?.front;
            const fittedPoint = fit?.seat;
            if (!seat?.host || !point || !front || !fittedPoint
                    || ![point.x,point.y,front.x,front.y,fittedPoint.x,fittedPoint.y].every(Number.isFinite))
                return null;
            return Object.assign({},frame,{
                front:Qt.point(point.x + front.x-fittedPoint.x,
                               point.y + front.y-fittedPoint.y)
            });
        }
        readonly property bool nativeWeldMoving: !!nativeHeadFrame
            && !!nativeSeat?.host?.paintingNativeMove
        readonly property point axis: headFrame.axis
        readonly property point tail: headFrame.junction
        readonly property bool contacting: pulled ? !!grip.candidate : !!fitted
        property real previewTension: 0
        readonly property real tension: pulled ? previewTension : fitted ? 1 : 0
        // The Qt/Wayland box follows the rotated parked barrel and stays
        // anchored to the original pickup frame while Qt owns the drag.
        readonly property point hitTip: grip.context?.tip ?? restSeat
        readonly property real hitAngle: grip.context?.angle ?? drawAngle
        readonly property rect hitBox: grip.bounds(hitTip, hitAngle, sleeveWidth, sleeveLength)
        x: hitBox.x
        y: hitBox.y
        width: hitBox.width
        height: hitBox.height
        // Remap based on paint intent, not inherited Qt window visibility.
        readonly property bool paintHead: lead.paintHeads
            && (grip.active || (pickedOrPaintable && (!socketKey || !!fitted)
                && (isFirst || !lead.factoryTailTucked)))
        visible: paintHead
        readonly property bool pickedOrPaintable: pulled || (parked || !!looseHome || !!savedLoosePose || !!fitted)
            && x+width>0 && x<lead.outputWidth && y+height>0 && y<lead.outputHeight
        enabled: visible
        pickupAllowed: lead.cordsVisible && !lead.layoutRosterFrozen && lead.captured===null && !lead.portPolicy?.busy()
        pickerAvailable: isFirst && lead.firstOutputPicker && fitted?.key === lead.initialSocket
        cordMiddleAvailable: isFirst && !!lead.firstHeadMiddleAction
            ? pickupAllowed : lead.middleAvailable(plug, isFirst ? b : a)
        cordMiddleDoubleAvailable: !(isFirst && lead.firstHeadMiddleAction)
        property bool headClickWasDrag: false
        onClicked: mouse => {
            if (mouse.button===Qt.LeftButton && isFirst && !headClickWasDrag)
                lead.firstHeadClickAction?.();
        }
        desktopSaveAvailable: !!lead.desktopPark && !lead.desktopParked && !!lead.desktopPose()
        onDesktopSave: lead.desktopPark(lead.desktopPose())
        HoverHandler { id: desktopGearHover }
        MediaDeckDesktopSaveKey {
            anchors.horizontalCenter:parent.horizontalCenter
            anchors.bottom:parent.bottom
            width:Math.min(parent.width,52)
            height:Math.min(parent.height,19)
            visible:plug.desktopSaveAvailable && desktopGearHover.hovered && !plug.pressed
            onRequested:plug.desktopSave()
        }
        onPickOutput: lead.pickFirstOutput()
        onCordMiddleClicked: {
            if (isFirst && lead.firstHeadMiddleAction) lead.firstHeadMiddleAction();
            else lead.middleTrace(plug, isFirst ? b : a);
        }
        onCordMiddleDoubleClicked: lead.middleReel(plug, isFirst ? b : a)
        pointerSpace: lead
        Accessible.role: pickerAvailable ? Accessible.Button : Accessible.Graphic
        activeFocusOnTab: enabled && pickerAvailable
        Accessible.onPressAction: if (pickerAvailable && enabled) lead.pickFirstOutput()
        Keys.onReturnPressed: if (pickerAvailable && enabled) lead.pickFirstOutput()
        Keys.onEnterPressed: if (pickerAvailable && enabled) lead.pickFirstOutput()
        Keys.onSpacePressed: if (pickerAvailable && enabled) lead.pickFirstOutput()
        Accessible.name: (isFirst ? lead.firstAccessibilityLabel : lead.secondAccessibilityLabel)
            || lead.endpointLabel + " " + (isFirst ? "one" : "two")
        Accessible.description: lead.allowManualPayout && mate.hasClaim && lead.known(mate.cordEnd)
            ? "Pull beyond the available slack to extend this cable." : ""
        property point grabNeckOffset
        property var lastRawHand: null
        readonly property var mate: isFirst ? b : a
        property real dragLeadLength: 0
        property real preGrabPaintLength: 0
        property bool manualPayout: false
        property real manualPayoutLength: 0
        property real dragInitialReach: 0
        property var towStart: null
        property point pullStartJunction
        property bool towMoved: false
        property var towState: null
        property var towTarget: null
        property var towPull: null
        property bool towMotionActive:false
        Timer {
            interval:16; repeat:true
            running:plug.towMotionActive && lead.captured===plug && mate.floatingEnd
            onTriggered:plug.stepTow()
        }
        function stepTow() {
            if (!towStart || !towTarget || !towPull || !mate.floatingEnd || lead.captured!==plug) {
                towMotionActive=false;return;
            }
            // A paused/restarted spring must resume from what is on-screen,
            // not from the original pickup pose used only to derive targets.
            const current=mate.tail;
            const previous=towState ?? {x:current.x,y:current.y,vx:0,vy:0};
            const next=Cord.towSpringStep(previous,towTarget,towPull,dragLeadLength);
            if (!next) {towMotionActive=false;return;}
            towState=next;
            towMoved=mate.towJunction(Qt.point(next.x,next.y),towPull,towStart,next.wobble) || towMoved;
            if (next.done) towMotionActive=false;
        }
        function aimTow(target,pull) {
            towTarget={x:target.x,y:target.y};
            towPull={x:pull.x,y:pull.y};
            if (!towMotionActive) {towMotionActive=true;stepTow();}
        }
        function stopTow() {
            towMotionActive=false;towState=null;towTarget=null;towPull=null;
        }
        readonly property bool floatingEnd: !hasClaim && !socketKey && paintHead
        function captureTow() {
            reelMotion.stop();
            // QML point properties are live wrappers. Store scalars so the
            // follower cannot read its own movement back as the next origin.
            const joint = tail;
            return {parking: grip.parkedOn(headId,lead.sourceScreen),
                junction:{x:joint.x,y:joint.y}, angle:restAngle};
        }
        function towJunction(junction, pull, initial, wobble=0) {
            if (!floatingEnd || grip.active) return false;
            const travel = Math.hypot(junction.x-initial.junction.x,junction.y-initial.junction.y);
            // Follow the taut strand, not the mate's grip rotation. Turning
            // about the rear joint keeps that joint on the same length budget.
            const response = 1-Math.exp(-travel / Math.max(4,sleeveLength * 1.2));
            let angle = Cord.towardYaw(junction,pull,initial.angle,response,wobble);
            let desired = steering.tipForNeck(junction,angle,paintedCordJoin);
            let tip = grip.constrainFreeTip(desired,angle);
            if (Math.hypot(tip.x-desired.x,tip.y-desired.y) > .2) {
                // Preserve the existing edge translation if the swivel would
                // stick part of the head out past the available output.
                angle = restAngle;
                desired = steering.tipForNeck(junction,angle,paintedCordJoin);
                tip = grip.constrainFreeTip(desired,angle);
            }
            if (Math.hypot(tip.x-restSeat.x,tip.y-restSeat.y)<.2
                    && Math.abs(angle-restAngle)<.2) return false;
            return grip.park({key:headId,screen:lead.sourceScreen,tip,angle});
        }
        function restoreTow(start) {
            if (!floatingEnd || grip.active) return;
            if (start?.parking) grip.park(start.parking);
            else grip.clearParking();
        }
        onPullArmed: {
            headClickWasDrag=false;
            rejectedSocketKey = "";
            mate.rejectedSocketKey = "";
            reelMotion.stop();
            cordTrace.stop();
            previewTension = 0;
            evidenceAtPickup = lead.pickupEvidence?.(headId) ?? null;
            // Sample the two paint witnesses before the hand owns their poses.
            const junction = presentedHeadFrame.junction;
            const farEnd = mate.cordEnd;
            const farJunction = mate.paintHead ? mate.presentedHeadFrame.junction : farEnd?.point;
            const both = paintHead && lead.known({point:farJunction});
            const unheldStock = both ? Cord.routeLength(lead.route) : 0;
            if (!grip.begin({key:headId, screen:lead.sourceScreen, origin:pullOrigin,
                    tip:restSeat, angle:drawAngle}, steering)) return;
            grabNeckOffset = Qt.point(junction.x-pullOrigin.x, junction.y-pullOrigin.y);
            pullStartJunction = junction;
            lastRawHand = null;
            insertionGuide = null;
            lastProbe = null;
            lastHand = null;
            sweptContact = false;
            manualPayout = lead.allowManualPayout && mate.hasClaim && lead.known(farEnd);
            manualPayoutLength = 0;
            preGrabPaintLength = unheldStock;
            const existingStock = lead.retainedLeadLength || lead.defaultLeadLength;
            dragLeadLength = both ? Cord.grabReach(existingStock, unheldStock,
                junction, farJunction, lead.outputWidth, lead.outputHeight, lead.scaleFactor) : 0;
            dragInitialReach = dragLeadLength;
            towStart = floatingEnd && mate.floatingEnd && dragLeadLength > 0 ? mate.captureTow() : null;
            towMoved = false;
            stopTow();
            lead.captured = plug;
            lead.portPolicy?.setActive(headId, true);
        }
        onPullMoved: delta => {
            headClickWasDrag=true;
            if (!grip.context || grip.context.screen !== lead.sourceScreen) return;
            lead.cableHeadMoved(headId, evidenceAtPickup);
            const rawHand = Qt.point(pullOrigin.x+delta.x, pullOrigin.y+delta.y);
            let point = Qt.point(rawHand.x+grabNeckOffset.x, rawHand.y+grabNeckOffset.y);
            const remoteEnd = mate.cordEnd;
            const anchored = dragLeadLength > .1 && mate.hasClaim && lead.known(remoteEnd);
            const inOutput = pointerOnOutput(rawHand);
            if (anchored) {
                const fixed = mate.fitted && mate.paintHead ? mate.seatedPaintFrame.junction : remoteEnd.point;
                if (manualPayout && inOutput) {
                    const distance = Math.hypot(fixed.x-point.x,fixed.y-point.y);
                    dragLeadLength = Cord.manualPayoutReach(dragInitialReach,dragLeadLength,distance,
                        lead.outputWidth,lead.outputHeight,lead.scaleFactor);
                    if (dragLeadLength > dragInitialReach+.1) manualPayoutLength = dragLeadLength;
                }
                const limited = Cord.restrictReach(fixed,point,dragLeadLength);
                point = Qt.point(limited.x,limited.y);
            }
            const state = grip.sample(delta, point, {depth:reliefJoin, canFit:false});
            const probe = state.contact;
            const canAttach = !lead.workspaceManaged || lead.looseLayerState.allowsNewConnection;
            const approach = inOutput && canAttach ? (lead.portPolicy?.homeNeck?.(point, headId, 26)
                ?? lead.portPolicy?.nearest(probe, headId, 26) ?? null) : null;
            const direct = inOutput && canAttach ? (lead.portPolicy?.homeNeck?.(point, headId, 13)
                ?? lead.portPolicy?.nearest(probe, headId, 13) ?? null) : null;
            const motion = lastHand ? Qt.point(point.x - lastHand.x, point.y - lastHand.y) : null;
            const swept = !direct && approach && lastProbe && motion
                ? lead.portPolicy?.swept?.(headId, approach.key, lastProbe, probe, motion,
                    sweptContact ? grip.candidate?.id : null) : null;
            let magnet = direct ?? swept;
            if (magnet && anchored) {
                const axis = steering.normal(socketAngle(magnet));
                const neck = reliefJoin + Math.max(0, (magnet.previewOutset ?? 0)-lead.seatedArtInset)*lead.scaleFactor;
                const fixed = mate.fitted && mate.paintHead ? mate.seatedPaintFrame.junction : remoteEnd.point;
                const reach = Math.hypot(magnet.seat.x+axis.x*neck-fixed.x,
                    magnet.seat.y+axis.y*neck-fixed.y);
                if (reach > dragLeadLength + 1) magnet = null;
            }
            const candidate = magnet ? {id:magnet.key, angle:socketAngle(magnet)} : null;
            previewTension = magnet ? 1 : approach
                ? Cord.snapTension(Math.hypot(probe.x-approach.seat.x,probe.y-approach.seat.y)) : 0;
            sweptContact = !!swept;
            lastProbe = probe;
            lastHand = point;
            lastRawHand = rawHand;
            const refused = !magnet && !direct && inOutput && canAttach
                ? lead.portPolicy?.nearestRejection?.(probe,headId,13,point) ?? null : null;
            rejectedSocketKey = refused?.key ?? "";
            const guide = magnet ?? approach ?? refused;
            insertionGuide = guide?.insertionLip ? guide : null;
            grip.aim({point,
                depth:reliefJoin, seatTip:magnet?.seat ?? null,
                angle:approach ? socketAngle(approach) : state.angle, candidate});
            // The picked plug's claim is retained until a valid release;
            // that must not keep its free mate pinned once the head is clearly
            // out of the socket in the same gesture.
            const liftedLastSeat = !!socketKey && !magnet && Math.hypot(
                rawHand.x-pullOrigin.x,rawHand.y-pullOrigin.y)>13;
            if (dragLeadLength>.1 && mate.floatingEnd && inOutput && (floatingEnd || liftedLastSeat)) {
                if (!towStart) towStart = mate.captureTow();
                const bearing = steering.normal(grip.angle);
                const offset = magnet
                    ? ((insertionGuide?.previewOutset ?? 0)-lead.seatedArtInset)*lead.scaleFactor : 0;
                const depth = paintedCordJoin+offset;
                const pull = Qt.point(grip.tip.x+bearing.x*depth,grip.tip.y+bearing.y*depth);
                const junction = Cord.followLooseEnd(towStart.junction,pullStartJunction,
                    pull,dragLeadLength,lead.scaleFactor);
                aimTow(junction,pull);
            } else stopTow();
        }
        onPullEnded: (_position,dropped) => {
            const workAllowed = !lead.workspaceManaged || lead.looseLayerState.allowsWorkDrop;
            const canAttach = !lead.workspaceManaged || lead.looseLayerState.allowsNewConnection;
            const rejectedPose = pointerOnOutput(_position) ? clearRejectedInsertion(insertionGuide) : null;
            const release = grip.finishOnOutput(headId,lead.sourceScreen,dropped,_position);
            if (!release || !canAttach || release.candidate?.id) rejectedSocketKey = "";
            // A rejected drop shows a clear, exposed pin rather than
            // looking attached at the uncommitted preview position.
            insertionGuide = null;
            previewTension = 0;
            let commitDrop = !!release;
            if (commitDrop && lead.allowDrop)
                commitDrop = lead.allowDrop(headId, release.candidate?.id ?? "", evidenceAtPickup) === true;
            const pickup = evidenceAtPickup;
            evidenceAtPickup = null;
            if (commitDrop) {
                grip.settle(release, {place: pose => grip.park(rejectedPose
                    ? Object.assign({}, pose, rejectedPose) : pose), commit: candidate => {
                    const retained = !sweptContact || (lastRawHand
                        && Math.hypot(_position.x - lastRawHand.x, _position.y - lastRawHand.y) <= 8);
                    socketKey = lead.portPolicy?.commit(retained && canAttach ? candidate?.id ?? "" : "",
                        headId, _position) ?? "";
                    return !!socketKey;
                }});
                rememberFitted();
            }
            // Adopt only the previously measured default, never the drag
            // distance. An explicit factory/reel size is owned elsewhere.
            if (commitDrop && manualPayoutLength > .1)
                lead.retainedLeadLength = manualPayoutLength;
            else if (commitDrop && !lead.retainedLeadLength && !lead.defaultLeadLength && dragInitialReach > .1)
                lead.defaultLeadLength = dragInitialReach;
            stopTow();
            if (!commitDrop && towMoved && towStart) mate.restoreTow(towStart);
            towStart = null;
            towMoved = false;
            dragLeadLength = 0;
            preGrabPaintLength = 0;
            manualPayout = false;
            manualPayoutLength = 0;
            dragInitialReach = 0;
            if (lead.captured===plug) {
                // Publish the final sample before returning to deferred paint.
                lead.rebuildPaintRoute();
                lead.captured=null;
            }
            lead.portPolicy?.setActive(headId, false);
            if (commitDrop && lead.desktopParked && release.insideOutput)
                lead.desktopDrop?.(lead.desktopPose(),_position,workAllowed);
            if (commitDrop) lead.cableHeadReleased(headId, socketKey, false, pickup);
        }
        readonly property color headSeamInk: cordArt.seamInk
        // The physical native window moves independently of its global
        // position witness. This copy is paint only and disappears on pickup;
        // the shared output grip, route and pickers remain authoritative.
        Loader {
            id: mountedArt
            parent: plug.nativeSeat?.host ?? plug
            z: plug.nativeSeat?.paintZ ?? 2
            active: !!plug.nativeHeadFrame
            visible: active && status === Loader.Ready
            sourceComponent: MediaDeckApolloSongHead {
                frame: plug.nativeHeadFrame
                localOrigin: Qt.point(0,0)
                pinSeated: true
                gripPressed: plug.pressed
                gripHovered: plug.containsMouse
                rejectedSignal: plug.rejectedSignal
                mateInHand: cordArt.mateInHand
                sourceComponent: plug.isFirst && lead.firstPlugArt ? lead.firstPlugArt : lead.plugArt
            }
        }
        Loader {
            id: mountedTail
            parent: plug.nativeSeat?.host ?? plug
            z: 1
            active: plug.nativeWeldMoving && !!lead.nativeWeld && lead.nativeWeld.isFirst === plug.isFirst
            sourceComponent: MediaDeckRubberLead {
                objectName: plug.objectName ? plug.objectName + "NativeTail" : ""
                cordRubberEdge: lead.rubberEdge
                cordRubberLight: lead.rubberLight
                cordRoundJacket: lead.rubberRoundJacket
                castUnderShadow: true
                shadowElevation: Lighting.elevation(0, lead.higherWorkPaint)
                readonly property var rope: lead.nativeWeld?.local ?? null
                readonly property var crop: Cord.bounds(rope, 9)
                readonly property var worldJoint: plug.isFirst ? rope?.a : rope?.b
                readonly property var frame: plug.nativeHeadFrame
                readonly property real dx: frame && worldJoint
                    ? frame.front.x + frame.axis.x * frame.depth - worldJoint.x : 0
                readonly property real dy: frame && worldJoint
                    ? frame.front.y + frame.axis.y * frame.depth - worldJoint.y : 0
                x: crop.x + dx; y: crop.y + dy
                width: crop.width; height: crop.height
                run: Cord.svg(rope,crop.x,crop.y)
                startScale: frame?.scale ?? lead.scaleFactor
                endScale: startScale
                cordsVisible: lead.cordsVisible
                startGrip: plug.isFirst ? frame : null
                endGrip: plug.isFirst ? null : frame
                startGlow: plug.isFirst ? plug.headSeamInk : "transparent"
                endGlow: plug.isFirst ? "transparent" : plug.headSeamInk
            }
        }
        MediaDeckApolloSongHead {
            id: cordArt
            visible: !mountedArt.visible && !(lead.overlayInsertionPreview
                && lead.captured === plug && ethernetInsertionPreview.visible && ethernetInsertionPreview.headInFrame)
            readonly property var endpoint: plug
            frame: plug.presentedHeadFrame
            localOrigin: Qt.point(plug.x, plug.y)
            pinSeated: !!frame?.seated
            gripPressed: plug.pressed
            gripHovered: plug.containsMouse
            rejectedSignal: plug.rejectedSignal
            mateInHand: plug.hasClaim && !plug.pulled && (plug.isFirst ? b.pulled : a.pulled)
                || lead.traceLight
            sourceComponent: plug.isFirst && lead.firstPlugArt ? lead.firstPlugArt : lead.plugArt
        }
    }
}
