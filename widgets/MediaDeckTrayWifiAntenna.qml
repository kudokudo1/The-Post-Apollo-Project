import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Networking
import "../components"
import "MediaDeckCordGeometry.js" as CordGeometry
import "MediaDeckScopedWifiIndicator.js" as WifiIndicator

Item {
    id: antenna
    objectName: "mediaDeckTrayWifiAntenna"
    required property bool controlsReady
    property Item controlsHost: null
    property real controlsLeft: -1
    property real controlsTop: 27
    property real supportDepth: 0
    property var material: null
    property bool statusOpen: false
    property var desktopGear: null
    readonly property var desktopRow: desktopGear?.parkedAntenna ?? null
    readonly property bool desktopParked: !!desktopRow
    property bool desktopReleased: false
    readonly property bool socketWorkspaceReady: !!workScreen && !!workMouth
        && attachedToHiFi && visible && controlsReady
    // An ejected or resumed antenna keeps its output and input even if
    // the mounted socket workspace tucks, moves, or leaves that output.
    readonly property bool desktopMastWork: desktopReleased && !antennaSeated && !desktopParked
        && !!looseScreen
        && (!socketWorkspaceReady || looseScreen !== workScreen)
    readonly property bool workspaceInputReady: desktopParked || desktopMastWork || controlsReady
    readonly property var parkedOutput: desktopRow
        ? Quickshell.screens.find(screen=>screen.name===desktopRow.output) ?? null : null
    function useDesktopPose(pose,screen) {
        if (!pose || !screen) return;
        antennaSeated=false;
        looseScreen=screen;
        looseNose=Qt.point(Math.max(14,Math.min(screen.width-3,pose.x)),
            Math.max(8,Math.min(screen.height-8,pose.y)));
        elbowSweep=pose.angle;
        closeStatus();
    }
    onDesktopRowChanged: if (desktopRow) useDesktopPose(desktopRow.ends[0],parkedOutput)
    onParkedOutputChanged: if (desktopRow) useDesktopPose(desktopRow.ends[0],parkedOutput)
    Connections {
        target: antenna.desktopGear
        function onAntennaResume(pose,screen) {
            antenna.useDesktopPose(pose,screen);
            antenna.desktopReleased = true;
        }
    }
    property var workScreen: null
    property var projectSocketPoint: null
    readonly property var workFrame: projectSocketPoint
        ? CordGeometry.mountedSocketFrame(fixedSocket,fixedSocket.contactCenter,projectSocketPoint) : null
    readonly property var workMouth: workFrame?.point ?? null
    readonly property var workSeatedContact: workMouth
        ? projectSocketPoint(fixedSocket,fixedSocket.seatedContact.x,fixedSocket.seatedContact.y) : null
    property rect workOpener: Qt.rect(0,0,0,0)
    property Component workOpenerArt
    // Static physical ruler; rotating or dragging cannot resize the mast.
    readonly property real shaftLengthRatio: 1.12
    // Straight mast reference only. The opener does not follow the hinge.
    readonly property point referenceGripTop: Qt.point(
        width + (fixedSocket.mastHingeX - 40) * pocket.scale,
        height / 2 + (fixedSocket.mastHingeY + (29.93 - 56) * shaftLengthRatio - 32) * pocket.scale)
    readonly property point seatedTrim: Qt.point(
        fixedSocket.seatedContact.x-fixedSocket.contactCenter.x,
        fixedSocket.seatedContact.y-fixedSocket.contactCenter.y)
    readonly property bool workspaceArt: desktopParked || desktopMastWork || !!workScreen && !!workMouth && attachedToHiFi
    // Exactly one surface owns the mounted antenna's pointer mask. When
    // the output workspace paints the mast, the deck's transparent pocket
    // must not intercept presses before the workspace can see them.
    readonly property bool workspaceOwnsMountedInput: workspaceArt && workspaceInputReady && workspace.visible
    property var looseNose: null
    property var looseScreen: null
    function saveToDesktop() {
        if (antennaSeated || desktopParked || !looseNose || !desktopGear) return false;
        return desktopGear.parkAntenna(looseScreen ?? workScreen,{x:looseNose.x,y:looseNose.y,angle:elbowSweep});
    }
    function parkOnOutput(x, y) {
        // Keep the rigid coupler grabbable, not a square the size of a
        // fully extended mast. At the left wall that old square excluded
        // the entire approach lane to the real socket.
        const horizontal = 2 + 7 * pocket.scale;
        const top = 2 + 14 * pocket.scale;
        const bottom = 2 + 6 * pocket.scale;
        const screen=desktopParked ? parkedOutput : desktopMastWork ? looseScreen : workScreen;
        if (!screen) return Qt.point(0,0);
        return Qt.point(Math.max(horizontal, Math.min(screen.width - horizontal, x)),
            Math.max(top, Math.min(screen.height - bottom, y)));
    }
    function pointNearMouth(p) {
        return !desktopParked && !desktopMastWork && controlsReady && !!p && !!workMouth && p.y<=workMouth.y+1.3*pocket.scale
            && Math.hypot(p.x-workMouth.x,p.y-workMouth.y)
            <= Math.max(5, 8*pocket.scale);
    }
    // Wired only once the actual Hi-Fi request owners enforce this state.
    // Networking is *read-only* here: never set the computer's Wi-Fi.
    property bool enforcementReady: false
    property bool attachedToHiFi: false
    property bool ownedAccessReady: false
    property bool wiredAccessReady: false
    property bool shaftRaised: false
    // Visual roles are derived from the existing accepted hit/gesture owner,
    // never a new mouse area or a second mechanical authority. Status (red
    // retraction/cyan observed access) stays on the tip, not the grip seams.
    readonly property int hoverHardwareRole: workspaceOwnsMountedInput ? workspaceGrip.hoverRole : radioSwitch.hoverRole
    readonly property int pressHardwareRole: workspaceOwnsMountedInput ? workspaceGrip.activeRole : radioSwitch.activeRole
    function hardwareState(role) {
        if (!workspaceInputReady) return "idle";
        const hovered=hoverHardwareRole===role, active=pressHardwareRole===role;
        const available=role===1 || !antennaSeated || tuningAllowed;
        if (!available) return hovered ? "unavailable-hover" : "unavailable";
        return active ? "engaged" : hovered ? "hover" : "ready";
    }
    function hardwareInk(role) {
        switch(hardwareState(role)) {
        case "engaged": return Colors.magenta;
        case "hover": return Colors.orange;
        case "ready": return Colors.yellow;
        case "unavailable": case "unavailable-hover": return Colors.red;
        default: return "transparent";
        }
    }
    function hardwareStrength(role) {
        switch(hardwareState(role)) {
        case "engaged": return 1;
        case "hover": return .86;
        case "ready": return .42;
        case "unavailable-hover": return .58;
        case "unavailable": return .20;
        default: return 0;
        }
    }
    readonly property color collarInteractionInk: hardwareInk(1)
    readonly property color telescopeInteractionInk: hardwareInk(2)
    readonly property color pivotInteractionInk: hardwareInk(3)
    // A seated antenna begins mechanically locked. Unlocking changes no
    // access state; eject and tuning are separate deliberate operations.
    property bool collarLocked: true
    readonly property bool tuningAllowed: controlsReady && antennaSeated && !collarLocked && !desktopParked
    readonly property var bands: ["AUTO","2.4 GHz","5 GHz","6 GHz"]
    property int bandIndex: 0
    readonly property string preferredBand: bands[bandIndex]
    readonly property var bandKeys: ["auto","2.4","5","6"]
    MediaDeckWifiSurvey {
        id:wifiSurvey
        preferredBand:antenna.bandKeys[antenna.bandIndex]
    }
    // Survey rows are observations, not account or connection authority.
    readonly property var eligibleYawRows: wifiSurvey.rows.filter(row=>!row.hidden
        && (bandIndex===0 || row.band===bandKeys[bandIndex])).slice(0,6)
    readonly property int yawIndex: Math.abs(elbowSweep)<16 || !eligibleYawRows.length ? -1
        : Math.min(eligibleYawRows.length-1,Math.max(0,Math.round((Math.abs(elbowSweep)-16)/27)))
    readonly property var requestedCandidate: yawIndex<0 ? wifiSurvey.candidate
        : eligibleYawRows[elbowSweep<0 ? eligibleYawRows.length-1-yawIndex : yawIndex]
    readonly property var activeNetwork: wifiSurvey.activeRows[0] ?? null
    onStatusOpenChanged: if (statusOpen) wifiSurvey.request(false); else wifiSurvey.clear()
    readonly property var pitchStops: [0,-24,24,48]
    signal tuningRequested(string band, real bearing)
    function lockCollar() {
        if (!controlsReady || !antennaSeated) return false;
        collarLocked=true;
        return true;
    }
    function releaseStep() {
        if (!controlsReady || !antennaSeated || desktopParked) return false;
        if (collarLocked) { collarLocked=false; return true; }
        return unplugAntenna();
    }
    function chooseBand(index) {
        if (!tuningAllowed || !Number.isInteger(index) || index<0 || index>=bands.length) return false;
        bandIndex=index;
        elbowPitch=pitchStops[index];
        tuningRequested(preferredBand,elbowSweep);
        return true;
    }
    function tiltStep(delta) {
        return delta!==0 && chooseBand(Math.max(0,Math.min(bands.length-1,bandIndex+(delta>0?1:-1))));
    }
    // Tuning is an explicit request for the future Signals route owner.
    // The pose alone never changes the computer Wi-Fi or grants access.
    property real elbowSweep: -9
    property real elbowPitch: 0
    function aimElbow(sweep, pitch) {
        if (antennaSeated && !tuningAllowed) return false;
        // Pitch has discrete band stops, so lateral aim cannot change it.
        if (!antennaSeated) elbowPitch = Math.max(-48, Math.min(48, pitch));
        if (workspaceArt) {
            elbowSweep = Math.max(-180, Math.min(180, sweep));
            return;
        }
        elbowSweep = Math.max(-23, Math.min(12, sweep));
    }
    property bool antennaSeated: true
    readonly property bool internetIntentEnabled: !desktopParked && enforcementReady && attachedToHiFi
        && antennaSeated && shaftRaised
    property var radio: Networking
    readonly property bool managed: radio?.backend === NetworkBackendType.NetworkManager
    readonly property bool hardwareEnabled: managed && radio.wifiHardwareEnabled
    readonly property bool systemWifiOn: managed && radio.wifiEnabled
    readonly property var adapter: managed
        ? radio.devices?.values?.find(device => device.type === DeviceType.Wifi) ?? null : null
    readonly property var observedWifiLink: adapter?.networks?.values?.find(network=>network.connected)??null
    readonly property bool connected: systemWifiOn && !!observedWifiLink
    readonly property string wirelessIconState: WifiIndicator.state(internetIntentEnabled,ownedAccessReady,
        connected,observedWifiLink?.signalStrength)
    readonly property string systemLabel: !managed || !adapter ? "WI-FI STATUS UNAVAILABLE"
        : !hardwareEnabled ? "COMPUTER WI-FI BLOCKED"
        : !systemWifiOn ? "COMPUTER WI-FI OFF"
        : connected ? "COMPUTER WI-FI CONNECTED" : "COMPUTER WI-FI DISCONNECTED"
    readonly property string label: !enforcementReady ? "HI-FI NETWORK"
        : !internetIntentEnabled ? "HI-FI OFFLINE"
        : ownedAccessReady ? "WI-FI ACCESS" : "HI-FI WAIT"
    function toggleStatus() {
        if (controlsReady && controlsHost) statusOpen = !statusOpen;
    }
    function closeStatus() { statusOpen = false; }
    function setShaftRaised(raised) {
        if (tuningAllowed && attachedToHiFi) shaftRaised = raised;
    }
    function requestHiFiAccess() {
        if (statusOpen) setShaftRaised(!shaftRaised);
    }
    function changeAntennaSeat() {
        if (desktopParked || !statusOpen || !controlsReady) return;
        if (antennaSeated) releaseStep();
        else if (!radioSwitch.pressed) radioSwitch.seatAt(radioSwitch.mouth);
    }
    function unplugAntenna() {
        if (!controlsReady || !antennaSeated || collarLocked) return false;
        if (socketWorkspaceReady) {
            looseScreen = workScreen;
            looseNose = parkOnOutput(workMouth.x, workMouth.y - 16 * pocket.scale);
            desktopReleased = true;
        }
        antennaSeated = false;
        closeStatus();
        return true;
    }
    onControlsReadyChanged: if (!controlsReady) closeStatus()
    onControlsHostChanged: closeStatus()

    // Only used when the parked sidewall is against the desktop edge.
    // This short backing flange physically joins the collar to the tray
    // pocket; it carries no extra input region.
    Rectangle {
        objectName: "mediaDeckWifiParkingFlange"
        readonly property real artScale: Math.min(antenna.width/40,antenna.height/64)
        x: antenna.width - antenna.supportDepth
        y: antenna.height/2 + (fixedSocket.mouthY+3-32)*artScale - height/2
        width: antenna.supportDepth + 3
        height: Math.max(8,12*artScale)
        radius: 2
        visible: antenna.supportDepth > 0
        color: antenna.material?.recess ?? "#302539"
        border.color: antenna.material?.edge ?? "#675b70"
    }

    // Paint the rigid assembly on the correct output, not in the clipped
    // socket pocket. Only the mast/coupler silhouette accepts input.
    PanelWindow {
        id: workspace
        screen: antenna.desktopParked ? antenna.parkedOutput
            : antenna.desktopMastWork ? antenna.looseScreen : antenna.workScreen
        visible: antenna.desktopParked ? !!screen
            : antenna.desktopMastWork || (antenna.workspaceArt && antenna.visible)
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        focusable: false
        // Hi-Fi itself is Overlay. Top would put this live grip beneath
        // the deck's input pocket, whose local mast handler is disabled.
        property QtObject looseLayerState: MediaDeckPortableLayerState {
            eligible: !antenna.antennaSeated && (antenna.desktopParked || antenna.desktopReleased && !!antenna.looseScreen)
            workingMode: antenna.desktopGear ? antenna.desktopGear.workOn(workspace.screen) === true : antenna.controlsReady
            grabActive: workspaceGrip.gesture === 1
            raiseOnAcquire: !antenna.desktopParked
            fallbackTier: antenna.desktopParked ? "bottom" : "overlay"
        }
        WlrLayershell.layer: looseLayerState.layer === "bottom" ? WlrLayer.Bottom : WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        // Paint the magnet's destination while an eligible drop is held.
        // Keep looseNose raw so pointer eligibility does not stick to the mount.
        readonly property bool dockPreview: workspaceGrip.gesture === 1 && workspaceGrip.moved
            && looseLayerState.allowsWorkDrop && antenna.looseScreen === screen && antenna.pointNearMouth(antenna.looseNose)
        readonly property point nose: antenna.antennaSeated || dockPreview || antenna.looseScreen !== screen
            ? (antenna.workMouth ?? Qt.point(-100,-100)) : (antenna.looseNose ?? antenna.workMouth)
        readonly property real artScale: antenna.desktopParked || antenna.desktopMastWork ? .84 : pocket.scale
        readonly property point paintNose: (antenna.antennaSeated || dockPreview)
            ? antenna.workSeatedContact ?? nose : nose
        readonly property point hinge: CordGeometry.mountedPoint(movingAssembly,workspaceGrip,fixedSocket.mastHingeX,fixedSocket.mastHingeY)
            ?? paintNose
        readonly property real radians: antenna.elbowSweep*Math.PI/180
        readonly property point mastTip: {
            // Witness pose changes explicitly before mapping the projected tip.
            const pose=antenna.elbowSweep+antenna.elbowPitch+mastForm.headY+artScale+hinge.x+hinge.y;
            return Number.isFinite(pose)
                ? CordGeometry.mountedPoint(mastForm,workspaceGrip,mastForm.width/2,mastForm.headY) ?? hinge
                : hinge;
        }
        readonly property real gripRadius: Math.max(3, (mastForm.width/2 + 3)*artScale)
        readonly property rect socketHit: !antenna.desktopParked && !antenna.desktopMastWork && antenna.workMouth
            ? Qt.rect(antenna.workMouth.x - 5*artScale, antenna.workMouth.y + artScale,
                10*artScale, (64-radioSwitch.mouth.y-1)*artScale)
            : Qt.rect(0,0,0,0)
        function overSocket(p) {
            return socketHit.width > 0 && p.x >= socketHit.x && p.x <= socketHit.x + socketHit.width
                && p.y >= socketHit.y && p.y <= socketHit.y + socketHit.height;
        }
        // Narrow segmented input strip follows the rotated shaft. Avoid a
        // bounding square that would swallow clicks through an angled mast.
        component MastGripRegion: Region {
            required property int band
            readonly property real t: band / 8
            x: Math.floor(workspace.hinge.x + (workspace.mastTip.x-workspace.hinge.x)*t - workspace.gripRadius)
            y: Math.floor(workspace.hinge.y + (workspace.mastTip.y-workspace.hinge.y)*t - workspace.gripRadius)
            width: Math.ceil(workspace.gripRadius * 2 + 1)
            height: width
            intersection: Intersection.Combine
        }
        mask: antenna.workspaceInputReady ? liveMask : emptyMask
        Region { id: emptyMask }
        Region {
            id: liveMask
            MastGripRegion { band: 0 }
            MastGripRegion { band: 1 }
            MastGripRegion { band: 2 }
            MastGripRegion { band: 3 }
            MastGripRegion { band: 4 }
            MastGripRegion { band: 5 }
            MastGripRegion { band: 6 }
            MastGripRegion { band: 7 }
            MastGripRegion { band: 8 }
            Region {
                x: Math.floor(workspace.socketHit.x)
                y: Math.floor(workspace.socketHit.y)
                width: Math.ceil(workspace.socketHit.width > 0 ? workspace.socketHit.width + 1 : 0)
                height: Math.ceil(workspace.socketHit.height > 0 ? workspace.socketHit.height + 1 : 0)
                intersection: Intersection.Combine
            }
            Region {
                // The rigid plug's paint and hit band share the same
                // seated contact, including its insertion depth.
                x: Math.floor(workspace.paintNose.x-7*workspace.artScale)
                y: Math.floor(workspace.paintNose.y-14*workspace.artScale)
                width: Math.ceil(14*workspace.artScale+1)
                height: Math.ceil(15*workspace.artScale+1)
                intersection: Intersection.Combine
            }
            Region {
                x: Math.floor(antenna.workOpener.x)
                y: Math.floor(antenna.workOpener.y)
                width: antenna.desktopParked || antenna.desktopMastWork ? 0 : Math.ceil(antenna.workOpener.width)
                height: antenna.desktopParked || antenna.desktopMastWork ? 0 : Math.ceil(antenna.workOpener.height)
                intersection: Intersection.Subtract
            }
        }
        Loader {
            // Same cap paint, no second hitbox; the antenna can pass below it.
            active: !antenna.desktopParked && !antenna.desktopMastWork && antenna.workOpener.width > 0
            sourceComponent: antenna.workOpenerArt
            x: antenna.workOpener.x; y: antenna.workOpener.y
            width: antenna.workOpener.width + 4; height: antenna.workOpener.height
            z: 5
        }
        MouseArea {
            id: workspaceGrip
            anchors.fill: parent
            enabled: antenna.workspaceInputReady
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
            hoverEnabled: true
            preventStealing: true
            property point pickup
            property point pickupNose
            property real pickupSweep
            property bool pickupRaised
            property bool moved: false
            property int gesture: 0 // 1 loose, 2 decide, 3 hinge, 4 telescope
            property real preview: -1
            property bool socketPress: false
            property int pressRole: 0
            function roleAt(p) {
                const part=overAssembly(p);
                if ((workspace.overSocket(p) && (antenna.antennaSeated || !part)) || overCollar(p)) return 1;
                if (!antenna.antennaSeated && part===3) {
                    const n=movingAssembly.mapFromItem(workspaceGrip,p.x,p.y);
                    if (n.y>=radioSwitch.mouth.y-6 && n.y<=radioSwitch.mouth.y+1 && Math.abs(n.x-radioSwitch.mouth.x)<=6) return 1;
                }
                return part;
            }
            readonly property int hoverRole: containsMouse && enabled ? roleAt(Qt.point(mouseX,mouseY)) : 0
            readonly property int activeRole: pressed ? (gesture===3 ? 3 : gesture===4 ? 2 : pressRole) : 0
            function overCollar(p) {
                if (!antenna.antennaSeated) return false;
                const n=movingAssembly.mapFromItem(workspaceGrip,p.x,p.y);
                return n.y>=radioSwitch.mouth.y-6 && n.y<=radioSwitch.mouth.y+1 && Math.abs(n.x-radioSwitch.mouth.x)<=6;
            }
            readonly property bool onHardware: containsMouse
                && (workspace.overSocket(Qt.point(mouseX,mouseY)) || overAssembly(Qt.point(mouseX,mouseY)) !== 0)
            cursorShape: pressed && gesture ? Qt.ClosedHandCursor
                : workspace.overSocket(Qt.point(mouseX,mouseY)) ? Qt.PointingHandCursor
                : onHardware ? Qt.OpenHandCursor : Qt.ArrowCursor
            function overAssembly(p) {
                const m = mastForm.mapFromItem(workspaceGrip,p.x,p.y);
                if (m.x >= -3 && m.x <= mastForm.width+3 && m.y >= mastForm.headY-4 && m.y <= mastForm.height+3) return m.y <= 32 ? 2 : 3;
                const n = movingAssembly.mapFromItem(workspaceGrip,p.x,p.y);
                return n.y >= radioSwitch.mouth.y-15 && n.y <= radioSwitch.mouth.y && Math.abs(n.x-radioSwitch.mouth.x)<=7 ? 3 : 0;
            }
            onPressed: mouse => {
                const hand = Qt.point(mouse.x,mouse.y);
                const assemblyPart = overAssembly(hand);
                // A loose head parked across the socket remains grabbable;
                // the fixed ring retains precedence when the mast is seated.
                socketPress = workspace.overSocket(hand) && (antenna.antennaSeated || !assemblyPart);
                const part = socketPress ? 0 : assemblyPart;
                if (!part && !socketPress) { pressRole=0; mouse.accepted=false; return; }
                pressRole=roleAt(hand);
                pickup=Qt.point(mouse.x,mouse.y); pickupNose=workspace.nose;
                pickupSweep=antenna.elbowSweep; pickupRaised=antenna.shaftRaised;
                moved=false; preview=-1;
                gesture=mouse.button !== Qt.LeftButton || (antenna.antennaSeated
                    && (!antenna.tuningAllowed || overCollar(hand))) ? 0 : antenna.antennaSeated ? part : 1;
            }
            function update(mouse) {
                const dx=mouse.x-pickup.x, dy=mouse.y-pickup.y;
                if (!gesture || !moved && Math.hypot(dx,dy)<5) return;
                moved=true;
                if (gesture===1) {
                    const desired=Qt.point(pickupNose.x+dx,pickupNose.y+dy);
                    // Keep the actual port reachable near the viewport edge.
                    antenna.looseScreen=workspace.screen;
                    antenna.looseNose=antenna.pointNearMouth(desired) ? desired : antenna.parkOnOutput(desired.x,desired.y);
                    return;
                }
                const angle=pickupSweep*Math.PI/180;
                const axial=dx*Math.sin(angle)-dy*Math.cos(angle);
                const lateral=dx*Math.cos(angle)+dy*Math.sin(angle);
                if (gesture===2) {
                    if (Math.abs(axial)>=Math.max(5,Math.abs(lateral)*1.28)) gesture=4;
                    else if (Math.abs(lateral)>=Math.max(5,Math.abs(axial)*1.28)) gesture=3;
                }
                if (gesture===3) antenna.aimElbow(Math.atan2(mouse.x-workspace.hinge.x,
                    workspace.hinge.y-mouse.y)*180/Math.PI,0);
                if (gesture===4) {
                    const travel=axial*(pickupRaised?-1:1);
                    const t=Math.max(0,Math.min(1,(travel-3)/Math.max(1,13*antenna.shaftLengthRatio*workspace.artScale-3)));
                    preview=pickupRaised?1-t:t;
                }
            }
            onPositionChanged: mouse => { if (pressed) update(mouse); }
            onReleased: mouse => {
                update(mouse);
                if (gesture===1 && moved && antenna.desktopParked && antenna.looseNose)
                    antenna.desktopGear?.dropAntenna(workspace.screen,
                        {x:antenna.looseNose.x,y:antenna.looseNose.y,angle:antenna.elbowSweep},
                        Qt.point(mouse.x,mouse.y),workspace.looseLayerState.allowsWorkDrop);
                else if (gesture===1 && moved && workspace.looseLayerState.allowsWorkDrop && antenna.pointNearMouth(antenna.looseNose))
                    radioSwitch.seatAt(radioSwitch.mouth);
                if (gesture===3 && moved && antenna.tuningAllowed)
                    antenna.tuningRequested(antenna.preferredBand,antenna.elbowSweep);
                if (gesture===4 && preview>=0 && Math.abs(preview-(pickupRaised?1:0))>=.38)
                    antenna.setShaftRaised(!pickupRaised);
                gesture=0; preview=-1; pressRole=0;
            }
            onCanceled: { gesture=0; preview=-1; pressRole=0; moved=true; }
            onClicked: mouse => {
                if (moved) return;
                const hand=Qt.point(mouse.x,mouse.y);
                if (mouse.button===Qt.MiddleButton) antenna.toggleStatus();
                else if (mouse.button===Qt.RightButton && (mouse.modifiers & Qt.ShiftModifier)
                        && !antenna.antennaSeated) antenna.saveToDesktop();
                else if (mouse.button===Qt.RightButton) antenna.releaseStep();
                else if (mouse.button===Qt.LeftButton && (socketPress || overCollar(hand))
                        && antenna.antennaSeated) antenna.lockCollar();
            }
            onDoubleClicked: mouse => { if (mouse.button===Qt.RightButton) mouse.accepted=true; }
            onWheel: wheel => {
                wheel.accepted=antenna.tuningAllowed && wheel.angleDelta.y!==0
                    && !!overAssembly(Qt.point(wheel.x,wheel.y));
                if (wheel.accepted) antenna.tiltStep(wheel.angleDelta.y);
            }
        }
    }

    MouseArea {
        id: radioSwitch
        objectName: "mediaDeckTrayWifiSwitch"
        anchors.fill: parent
        enabled: antenna.controlsReady
        hoverEnabled: enabled
        activeFocusOnTab: enabled
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        preventStealing: true
        // For a top grip, commit exactly one gesture after a stable bias.
        // Coordinates remain in the unrotated input area even after aim moves.
        property int pressKind: Qt.NoButton
        property int grab: 0
        property int pressRole: 0
        function roleAt(x,y) {
            if (overSocket(x,y) || overCollar(x,y)) return 1;
            const part=gripAt(x,y);
            if (!antenna.antennaSeated && part===2) {
                const n=movingAssembly.mapFromItem(radioSwitch,x,y);
                if (n.y>=radioSwitch.mouth.y-6 && n.y<=radioSwitch.mouth.y+1 && Math.abs(n.x-radioSwitch.mouth.x)<=6) return 1;
            }
            return part ? part+1 : 0;
        }
        readonly property int hoverRole: containsMouse && enabled ? roleAt(mouseX,mouseY) : 0
        readonly property int activeRole: pressed ? (grab===2 ? 3 : grab===3 ? 2 : pressRole) : 0
        property point pickup: Qt.point(0,0)
        property point shaftAxis: Qt.point(0,-1)
        property real shaftStroke: 13 * antenna.shaftLengthRatio
        property real pickupSweep: 0
        property real pickupPitch: 0
        property bool pickupRaised: false
        property bool moved: false
        property real shaftPreview: -1
        property point looseDrag: Qt.point(0,0)
        readonly property real threshold: 5
        readonly property real localScale: Math.max(.001, pocket.scale)
        // Mouth coordinates reference the fixed art, never the moving plug.
        readonly property point mouth: fixedSocket.contactCenter
        function overSocket(x,y) {
            const p = pocket.mapFromItem(radioSwitch,x,y);
            return p.y >= mouth.y + 1 && p.y <= 64 && Math.abs(p.x-mouth.x) <= 5;
        }
        function overCollar(x,y) {
            if (!antenna.antennaSeated || antenna.workspaceArt) return false;
            const n=movingAssembly.mapFromItem(radioSwitch,x,y);
            return n.y>=radioSwitch.mouth.y-6 && n.y<=radioSwitch.mouth.y+1 && Math.abs(n.x-radioSwitch.mouth.x)<=6;
        }
        function gripAt(x,y) {
            if (antenna.workspaceArt) return 0;
            const mast = mastForm.mapFromItem(radioSwitch,x,y);
            if (mast.x >= -3 && mast.x <= mastForm.width+3
                    && mast.y >= mastForm.headY-4 && mast.y <= mastForm.height+3)
                return mast.y <= 32 ? 1 : 2;
            const nut = movingAssembly.mapFromItem(radioSwitch,x,y);
            return nut.y >= mouth.y-15 && nut.y <= mouth.y+1 && Math.abs(nut.x-mouth.x) <= 7 ? 2 : 0;
        }
        // The tip conveys actual mechanical/network readback only. A
        // retracted red tip must not turn orange/magenta grip ink red.
        readonly property bool fullyRetracted: mastForm.headY >= 13.95
        readonly property bool accessObserved: antenna.internetIntentEnabled
            && antenna.ownedAccessReady && antenna.connected
        readonly property bool showingStateLight: fullyRetracted || accessObserved
        readonly property color interactionInk: fullyRetracted ? Colors.red : accessObserved ? Colors.cyan : "transparent"
        cursorShape: pressed && grab ? Qt.ClosedHandCursor
            : overSocket(mouseX,mouseY) ? Qt.PointingHandCursor
            : gripAt(mouseX,mouseY) ? Qt.OpenHandCursor : Qt.ArrowCursor
        Accessible.role: Accessible.Button
        Accessible.name: "Hi-Fi antenna socket status"
        Accessible.description: antenna.label
            + ". Middle-click for connection manager. Left-click the collar to lock. Right-click once to loosen, again to eject. While unlocked, drag to aim or telescope, scroll to tune band. Computer Wi-Fi is read-only."
        Accessible.onPressAction: antenna.toggleStatus()
        Keys.onSpacePressed: event => { if (!event.isAutoRepeat) antenna.toggleStatus(); }
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) antenna.toggleStatus(); }
        Keys.onLeftPressed: event => { antenna.aimElbow(antenna.elbowSweep-3,antenna.elbowPitch); }
        Keys.onRightPressed: event => { antenna.aimElbow(antenna.elbowSweep+3,antenna.elbowPitch); }
        Keys.onUpPressed: event => { antenna.tiltStep(1); }
        Keys.onDownPressed: event => { antenna.tiltStep(-1); }
        function updateGesture(mouse) {
            const dx = mouse.x-pickup.x, dy = mouse.y-pickup.y;
            const distance = Math.hypot(dx,dy);
            if (!moved && distance < threshold) return;
            moved = true;
            if (pressKind !== Qt.LeftButton) return;
            if (grab === 4) {
                looseDrag = Qt.point(Math.max(-5, Math.min(5,dx/localScale)),
                    Math.max(-12, Math.min(6,-4 + dy/localScale)));
                return;
            }
            const axial = dx*shaftAxis.x + dy*shaftAxis.y;
            const lateral = dx*(-shaftAxis.y) + dy*shaftAxis.x;
            if (grab === 1) {
                if (Math.abs(axial) >= Math.max(threshold,Math.abs(lateral)*1.28)) grab = 3;
                else if (Math.abs(lateral) >= Math.max(threshold,Math.abs(axial)*1.28)) grab = 2;
            }
            if (grab === 2) antenna.aimElbow(pickupSweep+dx*1.08,pickupPitch+dy*1.55);
            else if (grab === 3) {
                const travel = axial * (pickupRaised ? -1 : 1);
                const progress = Math.max(0,Math.min(1,(travel-3)/Math.max(1,shaftStroke-3)));
                shaftPreview = pickupRaised ? 1-progress : progress;
            }
        }
        // Both the direct drop and deliberate socket-menu fallback fit
        // through this single visible socket; neither operates host Wi-Fi.
        function seatAt(nose) {
            if (antenna.desktopParked || antenna.antennaSeated || !antenna.controlsReady || !antenna.attachedToHiFi
                    || !fixedSocket.visible || !pocket.visible || !nose
                    || nose.x < 0 || nose.x > pocket.width || nose.y < 0 || nose.y > pocket.height
                    || Math.abs(nose.x-mouth.x) > 1.45 || Math.abs(nose.y-mouth.y) > 1.3)
                return false;
            antenna.antennaSeated=true;
            antenna.collarLocked=true;
            antenna.desktopReleased=false;
            antenna.closeStatus();
            return true;
        }
        onPressed: mouse => {
            pickup = Qt.point(mouse.x,mouse.y);
            moved = false;
            pressKind = mouse.button;
            const part = gripAt(mouse.x,mouse.y);
            const socket = overSocket(mouse.x,mouse.y);
            if (!part && !socket) { pressRole=0; mouse.accepted=false; return; }
            pressRole=roleAt(mouse.x,mouse.y);
            if (pressKind !== Qt.LeftButton || socket || (antenna.antennaSeated
                    && (!antenna.tuningAllowed || overCollar(mouse.x,mouse.y)))) return;
            grab = antenna.antennaSeated ? part : 4;
            if (grab === 4) looseDrag=Qt.point(0,-4);
            pickupSweep = antenna.elbowSweep;
            pickupPitch = antenna.elbowPitch;
            pickupRaised = antenna.shaftRaised;
            const tip = mastForm.mapToItem(radioSwitch,mastForm.width/2,1);
            const base = mastForm.mapToItem(radioSwitch,mastForm.width/2,14);
            shaftStroke = Math.max(1,Math.hypot(tip.x-base.x,tip.y-base.y));
            shaftAxis = Qt.point((tip.x-base.x)/shaftStroke,(tip.y-base.y)/shaftStroke);
        }
        onPositionChanged: mouse => { if (pressed) updateGesture(mouse); }
        onReleased: mouse => {
            updateGesture(mouse);
            if (grab === 2 && moved && antenna.tuningAllowed)
                antenna.tuningRequested(antenna.preferredBand,antenna.elbowSweep);
            if (grab === 3 && shaftPreview >= 0
                    && Math.abs(shaftPreview-(pickupRaised ? 1 : 0)) >= .38)
                antenna.setShaftRaised(!pickupRaised);
            if (grab === 4 && moved) {
                // Use the very same translation as the painter; its scene
                // transform can still be a frame behind this release event.
                seatAt(Qt.point(mouth.x+looseDrag.x,mouth.y+looseDrag.y));
            }
            grab=0; shaftPreview=-1; pressRole=0;
        }
        onCanceled: { grab=0; shaftPreview=-1; pressRole=0; moved=true; pressKind=Qt.NoButton; }
        onClicked: mouse => {
            if (moved) return;
            if (!overSocket(mouse.x,mouse.y) && !gripAt(mouse.x,mouse.y)) return;
            if (mouse.button===Qt.MiddleButton) antenna.toggleStatus();
            else if (mouse.button===Qt.RightButton) antenna.releaseStep();
            else if (mouse.button===Qt.LeftButton && (overSocket(mouse.x,mouse.y) || overCollar(mouse.x,mouse.y)))
                antenna.lockCollar();
        }
        onDoubleClicked: mouse => { if (mouse.button===Qt.RightButton) mouse.accepted=true; }
        onWheel: wheel => {
            wheel.accepted = !pressed && antenna.tuningAllowed
                && !overSocket(wheel.x,wheel.y) && gripAt(wheel.x,wheel.y) !== 0 && wheel.angleDelta.y !== 0;
            if (wheel.accepted) antenna.tiltStep(wheel.angleDelta.y);
        }

        Item {
            id: pocket
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: 40; height: 64
            clip: true
            transformOrigin: Item.Right
            scale: Math.min(radioSwitch.width / width, radioSwitch.height / height)
            // The collar is fixed to the straight sidewall. This is antenna
            // hardware only, not a registered USB or audio connection.
            MediaDeckPx3AntennaHardware {
                id: fixedSocket
                objectName: "mediaDeckWifiFixedSocket"
                anchors.fill: parent
                part: "fixed"
                seated: antenna.antennaSeated
                // Fixed rim and movable collar carry the same actual action.
                Rectangle {
                    objectName: "mediaDeckWifiSocketSpill"
                    x: fixedSocket.mouthX-3.85; y: fixedSocket.mouthY+.55; width: 7.7; height: .65; radius: .32
                    color: antenna.collarInteractionInk
                    opacity: antenna.hardwareStrength(1)
                    visible: opacity>0 && antenna.antennaSeated
                    HaloGlow { glowEnabled: parent.visible; color: parent.color; spread: .55; blur: 1.1; baseOpacity: .42 }
                }
            }
            Item {
                id: movingAssembly
                // The wall ring above never moves. Pull the complete plug,
                // elbow and shaft out as one assembly, retaining mast state.
                parent: antenna.workspaceArt ? workspaceGrip : pocket
                width: 40; height: 64
                transformOrigin: Item.TopLeft
                scale: antenna.workspaceArt ? workspace.artScale : 1
                x: antenna.workspaceArt ? workspace.paintNose.x-radioSwitch.mouth.x*scale : 0
                y: antenna.workspaceArt ? workspace.paintNose.y-radioSwitch.mouth.y*scale : 0
                transform: Translate {
                    x: antenna.workspaceArt ? 0 : radioSwitch.grab === 4 ? radioSwitch.looseDrag.x : antenna.antennaSeated ? antenna.seatedTrim.x : 0
                    y: antenna.workspaceArt ? 0 : radioSwitch.grab === 4 ? radioSwitch.looseDrag.y : antenna.antennaSeated ? antenna.seatedTrim.y : -4
                    Behavior on x {
                        enabled: radioSwitch.grab !== 4
                        NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                    }
                    Behavior on y {
                        enabled: radioSwitch.grab !== 4
                        NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                    }
                }
                MediaDeckPx3AntennaHardware {
                    objectName: "mediaDeckWifiMovingPlug"
                    anchors.fill: parent
                    part: "plug"
                    collarPhase: antenna.collarLocked && antenna.antennaSeated ? 1 : 0
                    Behavior on collarPhase { NumberAnimation { duration:140 } }
                    Rectangle {
                        objectName: "mediaDeckWifiCollarInteractionRim"
                        x: fixedSocket.mouthX-3.65; y: fixedSocket.mouthY-3.75; width: 7.35; height: .56; radius: .28
                        color: antenna.collarInteractionInk
                        opacity: antenna.hardwareStrength(1)
                        visible: opacity>0
                        HaloGlow { glowEnabled: parent.visible; color: parent.color; spread: .55; blur: 1.1; baseOpacity: .45 }
                    }
                }
                Item {
                    x: fixedSocket.mastHingeX-3.75; y: fixedSocket.mastHingeY-55; width: 7.5; height: 55
                    transformOrigin: Item.Bottom
                    rotation: antenna.elbowSweep
                    Item {
                        id: mastForm
                        objectName: "mediaDeckWifiTelescopingShaft"
                        anchors.fill: parent
                        transform: [
                            Scale { origin.x: mastForm.width/2; origin.y: mastForm.height; yScale: antenna.shaftLengthRatio },
                            Rotation { origin.x:mastForm.width/2; origin.y:mastForm.height; axis.x:1; axis.y:0; axis.z:0; angle:antenna.elbowPitch }
                        ]
                        // The two nested silver tubes share one centerline. A drag
                        // moves the upper tube and disk, not the fixed L joint.
                        readonly property real shaftPreview: antenna.workspaceArt ? workspaceGrip.preview : radioSwitch.shaftPreview
                        property real headY: shaftPreview >= 0
                            ? 14 - 13*shaftPreview : antenna.shaftRaised ? 1 : 14
                        Behavior on headY {
                            enabled: radioSwitch.grab !== 3
                            NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                        }
                        Canvas {
                            objectName: "mediaDeckWifiTipHalo"
                            x: -2.25; y: mastForm.headY - 3.95
                            width: 12; height: 10
                            visible: radioSwitch.showingStateLight
                            readonly property color lightInk: radioSwitch.interactionInk
                            onLightInkChanged: requestPaint()
                            onVisibleChanged: if (visible) requestPaint()
                            onAvailableChanged: if (available) requestPaint()
                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.reset();
                                const glow=ctx.createRadialGradient(6,5,1,6,5,5);
                                glow.addColorStop(0,Qt.alpha(lightInk,.72));
                                glow.addColorStop(.49,Qt.alpha(lightInk,.49));
                                glow.addColorStop(1,Qt.alpha(lightInk,0));
                                ctx.fillStyle=glow;
                                ctx.fillRect(0,0,width,height);
                            }
                        }
                        MediaDeckPx3AntennaHardware {
                            objectName: "mediaDeckWifiChromeMast"
                            anchors.fill: parent
                            part: "shaft"
                            headY: mastForm.headY
                        }
                        // Exact machined joins move with the nested tubes;
                        // lower grip creases stay with the molded handle.
                        Repeater {
                            model: [
                                {center:16+(mastForm.headY-1)*.43, span:2.15, role:2},
                                {center:24+(mastForm.headY-1)*.19, span:2.9, role:2},
                                {center:33.45, span:3.45, role:3},
                                {center:35.15, span:3.68, role:3},
                                {center:36.85, span:3.92, role:3}
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                objectName: "mediaDeckWifiMastSeamLight"
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: modelData.center-height/2
                                width: modelData.span; height: .48; radius: .24
                                color: antenna.hardwareInk(modelData.role)
                                opacity: antenna.hardwareStrength(modelData.role)
                                visible: opacity>0; z: 2
                                HaloGlow { glowEnabled: parent.visible; color: parent.color; spread: .50; blur: .95; baseOpacity: .42 }
                            }
                        }
                    }
                }
                Rectangle {
                    id: pivotHead
                    objectName: "mediaDeckWifiPivotHead"
                    x: fixedSocket.mastHingeX-3.25; y: fixedSocket.mastHingeY-3.25; width: 6.5; height: 6.5; radius: 3.25
                    color: "#CBC2CE"; border.color: "#807386"
                    Rectangle {
                        objectName: "mediaDeckWifiPivotInteractionRim"
                        anchors.fill: parent; anchors.margins: .28
                        radius: width/2; color: "transparent"
                        border.width: .55; border.color: antenna.pivotInteractionInk
                        opacity: antenna.hardwareStrength(3); visible: opacity>0
                        HaloGlow { glowEnabled: parent.visible; color: parent.border.color; spread: .45; blur: 1.1; baseOpacity: .36 }
                    }
                    Rectangle {
                        anchors.centerIn: parent
                        width: 3.2; height: .85; rotation: -15 + antenna.elbowSweep
                        color: "#534B5A"
                    }
                }
            }
        }
    }

    FocusScope {
        id: statusSheet
        objectName: "mediaDeckTrayWifiStatus"
        parent: antenna.controlsHost ?? antenna
        x: antenna.controlsLeft >= 0 ? antenna.controlsLeft : Math.round((parent.width-width)/2)
        y: antenna.controlsTop
        width: Math.min(254, parent.width - 16)
        height: desktopKey.visible ? 240 : 216
        z: 50
        visible: antenna.statusOpen && antenna.controlsReady && !!antenna.controlsHost
        onVisibleChanged: if (visible) statusSheet.forceActiveFocus()
        Keys.onEscapePressed: antenna.closeStatus()

        Rectangle {
            anchors.fill: parent
            radius: 4
            color: antenna.material?.base ?? "#20162c"
            border.color: Colors.cyan
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
        }
        GohuText {
            x: 9; y: 8; width: parent.width - 18
            text: "HI-FI INTERNET"
            color: Colors.cyan; font.pixelSize: 11
        }
        GohuText {
            x: 9; y: 26; width: parent.width - 18
            text: antenna.wiredAccessReady ? "Hi-Fi access allowed via APOLLO CONSOLE cable."
                : !antenna.enforcementReady ? "Hi-Fi internet controls are not wired yet."
                : !antenna.attachedToHiFi ? "Dock Control Tray to enable Hi-Fi access."
                : !antenna.antennaSeated ? "Plug the antenna into its collar."
                : !antenna.shaftRaised ? "Hi-Fi internet is disabled."
                : antenna.ownedAccessReady ? "Hi-Fi internet access is allowed."
                : "Waiting for Hi-Fi access permission."
            wrapMode: Text.Wrap
            color: Colors.white; font.pixelSize: 10
        }
        GohuText {
            x: 9; y: 52; width: parent.width - 18
            text: antenna.systemLabel
            color: "#b8afbf"; font.pixelSize: 8
            elide: Text.ElideRight
        }
        GohuText {
            x: 9; y: 64; width: parent.width - 18
            text: "BAND REQUEST // "+antenna.preferredBand+" / NOT APPLIED"
            color: "#b8afbf"; font.pixelSize: 8
            wrapMode: Text.Wrap
        }
        GohuText {
            x: 9; y: 78; width: parent.width - 18
            text: antenna.collarLocked ? "COLLAR LOCKED // RIGHT CLICK TO LOOSEN" : "COLLAR LOOSE // LEFT CLICK TO LOCK"
            color: Colors.white; font.pixelSize: 8; elide: Text.ElideRight
        }
        Row {
            x:7; y:94; spacing:3
            Repeater {
                model: antenna.bands
                delegate: ActionButton {
                    required property string modelData
                    required property int index
                    width: Math.floor((statusSheet.width-23)/4); height: 28
                    label: modelData; labelPixelSize: 8; contentPadding: 1
                    plasticMaterial: antenna.material
                    available: antenna.tuningAllowed
                    selected: antenna.bandIndex===index
                    onTriggered: antenna.chooseBand(index)
                }
            }
        }
        GohuText {
            x:9; y:125; width:parent.width-18
            textFormat: Text.PlainText
            text: wifiSurvey.busy ? "READING NETWORK OBSERVATIONS"
                : antenna.requestedCandidate ? ("OBSERVED TARGET // "+(antenna.requestedCandidate.ssid || "HIDDEN")
                    +" // "+(antenna.requestedCandidate.band==="unknown" ? "UNKNOWN" : antenna.requestedCandidate.band+" GHz")+(wifiSurvey.candidateFallback ? " / FALLBACK" : ""))
                : "NO OBSERVED CANDIDATE"
            color: Colors.white; font.pixelSize: 8; elide:Text.ElideRight
        }
        GohuText {
            x:9; y:138; width:parent.width-18
            textFormat: Text.PlainText
            text: antenna.activeNetwork ? "HOST // "+(antenna.activeNetwork.ssid || "HIDDEN")
                +" // "+(antenna.activeNetwork.band==="unknown" ? "UNKNOWN" : antenna.activeNetwork.band+" GHz") : "HOST BAND UNKNOWN"
            color:"#b8afbf"; font.pixelSize:8; elide:Text.ElideRight
        }
        ActionButton {
            id: scanKey
            x:7; y:151; width:Math.floor((parent.width-20)/2); height:26
            available:!wifiSurvey.busy
            label:"SCAN"; labelPixelSize:9; contentPadding:2
            plasticMaterial:antenna.material
            Accessible.name:"Scan nearby Wi-Fi networks without changing the connection"
            onTriggered:wifiSurvey.request(true)
        }
        ActionButton {
            x:scanKey.x+scanKey.width+6; y:scanKey.y; width:scanKey.width; height:scanKey.height
            available:antenna.antennaSeated && antenna.controlsReady
            label:antenna.collarLocked ? "UNLOCK" : "LOCK"
            labelPixelSize:9; contentPadding:2; plasticMaterial:antenna.material
            onTriggered: if(antenna.collarLocked) antenna.releaseStep(); else antenna.lockCollar()
        }
        ActionButton {
            id: closeKey
            objectName: "mediaDeckWifiStatusClose"
            x: 7; y: 184; width: Math.floor((parent.width-26)/3); height: 26
            label: "CLOSE"
            labelPixelSize: 9; contentPadding: 2
            plasticMaterial: antenna.material
            activeFocusOnTab: visible
            Accessible.name: "Close Hi-Fi internet status"
            Keys.onReturnPressed: event => { if (!event.isAutoRepeat) antenna.closeStatus(); }
            Keys.onSpacePressed: event => { if (!event.isAutoRepeat) antenna.closeStatus(); }
            onTriggered: antenna.closeStatus()
        }
        ActionButton {
            id: seatKey
            objectName: "mediaDeckWifiAntennaSeat"
            x: closeKey.x + closeKey.width + 6; y: closeKey.y
            width: closeKey.width; height: closeKey.height
            available: antenna.controlsReady && antenna.statusOpen
                && (antenna.antennaSeated ? !antenna.collarLocked : antenna.attachedToHiFi)
            label: antenna.antennaSeated ? "EJECT" : "PLUG IN"
            labelPixelSize: 9; contentPadding: 1
            plasticMaterial: antenna.material
            activeFocusOnTab: visible && available
            Accessible.name: antenna.antennaSeated ? "Eject unlocked antenna" : "Plug the Hi-Fi antenna into this socket"
            Keys.onReturnPressed: event => { if (!event.isAutoRepeat) antenna.changeAntennaSeat(); }
            Keys.onSpacePressed: event => { if (!event.isAutoRepeat) antenna.changeAntennaSeat(); }
            onTriggered: antenna.changeAntennaSeat()
        }
        MediaDeckDesktopSaveKey {
            id: desktopKey
            x: 7; y: 214
            width: parent.width - 14
            visible: !antenna.antennaSeated && !antenna.desktopParked && !!antenna.looseNose && !!antenna.desktopGear
            onRequested: antenna.saveToDesktop()
        }
        ActionButton {
            objectName: "mediaDeckWifiHiFiAccess"
            x: seatKey.x + seatKey.width + 6; y: closeKey.y
            width: parent.width-x-7; height: closeKey.height
            available: antenna.statusOpen && antenna.tuningAllowed && antenna.attachedToHiFi
            label: antenna.shaftRaised ? "LOWER" : "RAISE"
            labelPixelSize: 9; contentPadding: 2
            plasticMaterial: antenna.material
            activeFocusOnTab: visible && available
            Accessible.name: antenna.shaftRaised ? "Lower Hi-Fi antenna" : "Raise Hi-Fi antenna"
            Accessible.description: "Computer Wi-Fi and other apps are unchanged."
            Keys.onReturnPressed: event => { if (!event.isAutoRepeat) antenna.requestHiFiAccess(); }
            Keys.onSpacePressed: event => { if (!event.isAutoRepeat) antenna.requestHiFiAccess(); }
            onTriggered: antenna.requestHiFiAccess()
        }
    }

}
