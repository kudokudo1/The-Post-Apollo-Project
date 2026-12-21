import QtQuick
import Quickshell.Networking
import "../components"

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
    // Wired only once the actual Hi-Fi request owners enforce this state.
    // Networking is *read-only* here: never set the computer's Wi-Fi.
    property bool enforcementReady: false
    property bool attachedToHiFi: false
    property bool ownedAccessReady: false
    property bool shaftRaised: false
    // Mechanical pose only. These angles deliberately never participate in
    // internetIntentEnabled or in the network read-back.
    property real elbowSweep: -9
    property real elbowPitch: 0
    function aimElbow(sweep, pitch) {
        elbowPitch = Math.max(0, Math.min(76, pitch));
        // Clamp the projected chrome to the actual 40-unit mounting pocket.
        const reach = Math.max(1, 55 * Math.cos(elbowPitch * Math.PI / 180));
        const leftStop = Math.asin(Math.min(1, 21 / reach)) * 180 / Math.PI;
        const rightStop = Math.asin(Math.min(1, 11 / reach)) * 180 / Math.PI;
        elbowSweep = Math.max(-Math.min(68, leftStop), Math.min(Math.min(58, rightStop), sweep));
    }
    property bool antennaSeated: true
    readonly property bool internetIntentEnabled: enforcementReady && attachedToHiFi
        && antennaSeated && shaftRaised
    property var radio: Networking
    readonly property bool managed: radio?.backend === NetworkBackendType.NetworkManager
    readonly property bool hardwareEnabled: managed && radio.wifiHardwareEnabled
    readonly property bool systemWifiOn: managed && radio.wifiEnabled
    readonly property var adapter: managed
        ? radio.devices?.values?.find(device => device.type === DeviceType.Wifi) ?? null : null
    readonly property bool connected: systemWifiOn
        && !!adapter?.networks?.values?.find(network => network.connected)
    readonly property string systemLabel: !managed || !adapter ? "WI-FI STATUS UNAVAILABLE"
        : !hardwareEnabled ? "COMPUTER WI-FI BLOCKED"
        : !systemWifiOn ? "COMPUTER WI-FI OFF"
        : connected ? "COMPUTER WI-FI CONNECTED" : "COMPUTER WI-FI DISCONNECTED"
    readonly property string label: !enforcementReady ? "HI-FI NETWORK"
        : !internetIntentEnabled ? "HI-FI OFFLINE"
        : ownedAccessReady ? "HI-FI ACCESS" : "HI-FI WAIT"
    function toggleStatus() {
        if (controlsReady && controlsHost) statusOpen = !statusOpen;
    }
    function closeStatus() { statusOpen = false; }
    function setShaftRaised(raised) {
        if (controlsReady && attachedToHiFi) shaftRaised = raised;
    }
    function requestHiFiAccess() {
        if (statusOpen) setShaftRaised(!shaftRaised);
    }
    function changeAntennaSeat() {
        if (!statusOpen || !controlsReady) return;
        if (antennaSeated) unplugAntenna();
        else if (!radioSwitch.pressed) radioSwitch.seatAt(radioSwitch.mouth);
    }
    function unplugAntenna() {
        if (!controlsReady || !antennaSeated) return;
        antennaSeated = false;
        closeStatus();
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
        y: antenna.height/2 + 24*artScale - height/2
        width: antenna.supportDepth + 3
        height: Math.max(8,12*artScale)
        radius: 2
        visible: antenna.supportDepth > 0
        color: antenna.material?.recess ?? "#302539"
        border.color: antenna.material?.edge ?? "#675b70"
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
        property point pickup: Qt.point(0,0)
        property point shaftAxis: Qt.point(0,-1)
        property real shaftStroke: 13
        property real pickupSweep: 0
        property real pickupPitch: 0
        property bool pickupRaised: false
        property bool moved: false
        property real shaftPreview: -1
        property point looseDrag: Qt.point(0,0)
        readonly property real threshold: 5
        readonly property real localScale: Math.max(.001, pocket.scale)
        // Mouth coordinates reference the fixed art, never the moving plug.
        readonly property point mouth: Qt.point(fixedSocket.mouthX,fixedSocket.mouthY)
        function overSocket(x,y) {
            const p = pocket.mapFromItem(radioSwitch,x,y);
            return p.x >= mouth.x + 1 && p.x <= 40 && Math.abs(p.y-mouth.y) <= 5;
        }
        function gripAt(x,y) {
            const mast = mastForm.mapFromItem(radioSwitch,x,y);
            if (mast.x >= -3 && mast.x <= mastForm.width+3
                    && mast.y >= mastForm.headY-4 && mast.y <= mastForm.height+3)
                return mast.y <= 32 ? 1 : 2;
            const nut = movingAssembly.mapFromItem(radioSwitch,x,y);
            return nut.x >= 19 && nut.x <= 36.7 && Math.abs(nut.y-56) <= 7 ? 2 : 0;
        }
        readonly property bool litHardware: (containsMouse && (overSocket(mouseX,mouseY) || gripAt(mouseX,mouseY)))
            || (pressed && grab !== 0)
        readonly property color interactionInk: pressed ? Colors.magenta : Colors.orange
        cursorShape: pressed && grab ? Qt.ClosedHandCursor
            : overSocket(mouseX,mouseY) ? Qt.PointingHandCursor
            : gripAt(mouseX,mouseY) ? Qt.OpenHandCursor : Qt.ArrowCursor
        Accessible.role: Accessible.Button
        Accessible.name: "Hi-Fi antenna socket status"
        Accessible.description: antenna.label
            + ". Select the socket for status. Drag the antenna sideways to aim or along its shaft to telescope. Scroll to adjust length, middle-click the antenna to retract, or right-click it to unplug. Computer Wi-Fi is read-only."
        Accessible.onPressAction: antenna.toggleStatus()
        Keys.onSpacePressed: event => { if (!event.isAutoRepeat) antenna.toggleStatus(); }
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) antenna.toggleStatus(); }
        Keys.onLeftPressed: event => { antenna.aimElbow(antenna.elbowSweep-3,antenna.elbowPitch); }
        Keys.onRightPressed: event => { antenna.aimElbow(antenna.elbowSweep+3,antenna.elbowPitch); }
        Keys.onUpPressed: event => { antenna.aimElbow(antenna.elbowSweep,antenna.elbowPitch-4); }
        Keys.onDownPressed: event => { antenna.aimElbow(antenna.elbowSweep,antenna.elbowPitch+4); }
        function updateGesture(mouse) {
            const dx = mouse.x-pickup.x, dy = mouse.y-pickup.y;
            const distance = Math.hypot(dx,dy);
            if (!moved && distance < threshold) return;
            moved = true;
            if (pressKind !== Qt.LeftButton) return;
            if (grab === 4) {
                looseDrag = Qt.point(Math.max(-12, Math.min(6,-4 + dx/localScale)),
                    Math.max(-5, Math.min(5,dy/localScale)));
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
            if (antenna.antennaSeated || !antenna.controlsReady || !antenna.attachedToHiFi
                    || !fixedSocket.visible || !pocket.visible || !nose
                    || nose.x < 0 || nose.x > pocket.width || nose.y < 0 || nose.y > pocket.height
                    || Math.abs(nose.x-mouth.x) > 1.3 || Math.abs(nose.y-mouth.y) > 1.45)
                return false;
            antenna.antennaSeated=true;
            antenna.closeStatus();
            return true;
        }
        onPressed: mouse => {
            pickup = Qt.point(mouse.x,mouse.y);
            moved = false;
            pressKind = mouse.button;
            const part = gripAt(mouse.x,mouse.y);
            const socket = overSocket(mouse.x,mouse.y);
            if (!part && !socket) { mouse.accepted=false; return; }
            if (pressKind !== Qt.LeftButton || socket) return;
            grab = antenna.antennaSeated ? part : 4;
            if (grab === 4) looseDrag=Qt.point(-4,0);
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
            if (grab === 3 && shaftPreview >= 0
                    && Math.abs(shaftPreview-(pickupRaised ? 1 : 0)) >= .38)
                antenna.setShaftRaised(!pickupRaised);
            if (grab === 4 && moved) {
                // Use the very same translation as the painter; its scene
                // transform can still be a frame behind this release event.
                seatAt(Qt.point(mouth.x+looseDrag.x,mouth.y+looseDrag.y));
            }
            grab=0; shaftPreview=-1;
        }
        onCanceled: { grab=0; shaftPreview=-1; moved=true; pressKind=Qt.NoButton; }
        onClicked: mouse => {
            if (moved) return;
            if (overSocket(mouse.x,mouse.y)) {
                if (mouse.button===Qt.LeftButton || mouse.button===Qt.MiddleButton) antenna.toggleStatus();
                return;
            }
            if (!gripAt(mouse.x,mouse.y)) return;
            if (mouse.button===Qt.MiddleButton) antenna.setShaftRaised(false);
            else if (mouse.button===Qt.RightButton) antenna.unplugAntenna();
        }
        onWheel: wheel => {
            wheel.accepted = !pressed && antenna.antennaSeated
                && !overSocket(wheel.x,wheel.y) && gripAt(wheel.x,wheel.y) !== 0 && wheel.angleDelta.y !== 0;
            if (wheel.accepted) antenna.setShaftRaised(wheel.angleDelta.y > 0);
        }

        Item {
            id: pocket
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: 40; height: 64
            clip: true
            transformOrigin: Item.Right
            scale: Math.min(radioSwitch.width / width, radioSwitch.height / height)
            Canvas {
                objectName: "mediaDeckWifiSocketSpill"
                x: 20; y: 46; width: 20; height: 18
                visible: radioSwitch.litHardware && antenna.antennaSeated
                readonly property color lightInk: radioSwitch.interactionInk
                onLightInkChanged: requestPaint()
                onVisibleChanged: if (visible) requestPaint()
                onAvailableChanged: if (available) requestPaint()
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    const glow = ctx.createRadialGradient(15,10,1,15,10,13.5);
                    glow.addColorStop(0,Qt.alpha(lightInk,.75));
                    glow.addColorStop(.40,Qt.alpha(lightInk,.28));
                    glow.addColorStop(1,Qt.alpha(lightInk,0));
                    ctx.fillStyle = glow;
                    ctx.fillRect(0,0,width,height);
                }
            }
            // The collar is fixed to the straight sidewall. This is antenna
            // hardware only, not a registered USB or audio connection.
            MediaDeckPx3AntennaHardware {
                id: fixedSocket
                objectName: "mediaDeckWifiFixedSocket"
                anchors.fill: parent
                part: "fixed"
                seated: antenna.antennaSeated
            }
            Item {
                id: movingAssembly
                // The wall ring above never moves. Pull the complete plug,
                // elbow and shaft out as one assembly, retaining mast state.
                anchors.fill: parent
                transform: Translate {
                    x: radioSwitch.grab === 4 ? radioSwitch.looseDrag.x : antenna.antennaSeated ? 0 : -4
                    y: radioSwitch.grab === 4 ? radioSwitch.looseDrag.y : 0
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
                }
                Item {
                    id: mastForm
                    objectName: "mediaDeckWifiTelescopingShaft"
                    x: 21.25; y: 1; width: 7.5; height: 55
                    transformOrigin: Item.Bottom
                    rotation: antenna.elbowSweep
                    transform: Scale {
                        origin.x: mastForm.width/2
                        origin.y: mastForm.height
                        yScale: Math.cos(antenna.elbowPitch * Math.PI / 180)
                    }
                    // The two nested silver tubes share one centerline. A drag
                    // moves the upper tube and disk, not the fixed L joint.
                    property real headY: radioSwitch.shaftPreview >= 0
                        ? 14 - 13*radioSwitch.shaftPreview : antenna.shaftRaised ? 1 : 14
                    Behavior on headY {
                        enabled: radioSwitch.grab !== 3
                        NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                    }
                    Canvas {
                        objectName: "mediaDeckWifiTipHalo"
                        x: -2.25; y: mastForm.headY - 3.95
                        width: 12; height: 10
                        visible: radioSwitch.litHardware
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
                    Repeater {
                        model: [
                            {center:21.12, span:3.45, strength:.58},
                            {center:39.9, span:4.4, strength:.72},
                            {center:54.5, span:4.4, strength:.46}
                        ]
                        delegate: Item {
                            id: seam
                            required property var modelData
                            objectName: "mediaDeckWifiMastSeamLight"
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: modelData.center - height/2
                            width: modelData.span + .6
                            height: 2.3
                            visible: radioSwitch.litHardware
                            z: 2
                            Rectangle {
                                anchors.fill: parent
                                radius: .8
                                gradient: Gradient {
                                    GradientStop { position: 0; color: Qt.alpha(radioSwitch.interactionInk,0) }
                                    GradientStop { position: .50; color: Qt.alpha(radioSwitch.interactionInk,seam.modelData.strength*.30) }
                                    GradientStop { position: 1; color: Qt.alpha(radioSwitch.interactionInk,0) }
                                }
                            }
                            Rectangle {
                                anchors.centerIn: parent
                                width: seam.modelData.span; height: .53
                                radius: .26
                                color: Qt.alpha(radioSwitch.interactionInk,seam.modelData.strength)
                            }
                        }
                    }
                }
                Rectangle {
                    id: pivotHead
                    objectName: "mediaDeckWifiPivotHead"
                    x: 21.75; y: 52.75; width: 6.5; height: 6.5; radius: 3.25
                    color: "#CBC2CE"; border.color: "#807386"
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
        height: 119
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
            text: !antenna.enforcementReady ? "Hi-Fi internet controls are not wired yet."
                : !antenna.attachedToHiFi ? "Dock Control Tray to enable Hi-Fi access."
                : !antenna.antennaSeated ? "Plug the antenna into its collar."
                : !antenna.shaftRaised ? "Hi-Fi internet is disabled."
                : antenna.ownedAccessReady ? "Hi-Fi internet access is allowed."
                : "Waiting for the Hi-Fi internet connection."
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
            text: "Computer Wi-Fi and other apps are unchanged."
            color: "#b8afbf"; font.pixelSize: 8
            wrapMode: Text.Wrap
        }
        ActionButton {
            id: closeKey
            objectName: "mediaDeckWifiStatusClose"
            x: 7; y: 87; width: Math.floor((parent.width-26)/3); height: 26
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
                && (antenna.antennaSeated || antenna.attachedToHiFi)
            label: antenna.antennaSeated ? "UNPLUG" : "PLUG IN"
            labelPixelSize: 9; contentPadding: 1
            plasticMaterial: antenna.material
            activeFocusOnTab: visible && available
            Accessible.name: antenna.antennaSeated ? "Unplug the Hi-Fi antenna" : "Plug the Hi-Fi antenna into this socket"
            Keys.onReturnPressed: event => { if (!event.isAutoRepeat) antenna.changeAntennaSeat(); }
            Keys.onSpacePressed: event => { if (!event.isAutoRepeat) antenna.changeAntennaSeat(); }
            onTriggered: antenna.changeAntennaSeat()
        }
        ActionButton {
            objectName: "mediaDeckWifiHiFiAccess"
            x: seatKey.x + seatKey.width + 6; y: closeKey.y
            width: parent.width-x-7; height: closeKey.height
            available: antenna.controlsReady && antenna.statusOpen && antenna.attachedToHiFi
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
