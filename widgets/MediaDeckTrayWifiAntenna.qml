import QtQuick
import QtQuick.Shapes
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
        elbowSweep = Math.max(-18, Math.min(9, sweep));
        elbowPitch = Math.max(0, Math.min(52, pitch));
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
        if (statusOpen && controlsReady) antennaSeated = !antennaSeated;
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
        property int pressKind: Qt.NoButton
        property point pickup: Qt.point(0,0)
        property point shaftAxis: Qt.point(0,-1)
        property bool shaftGrab: false
        property bool elbowGrab: false
        property bool dragCommitted: false
        property bool consumedDrag: false
        property real pickupSweep: 0
        property real pickupPitch: 0
        readonly property real holdThreshold: Math.max(12, height*.14)
        readonly property real pivotThreshold: 5
        function overElbow(x,y) {
            const p = pivotHead.mapFromItem(radioSwitch,x,y);
            const dx = p.x - pivotHead.width/2, dy = p.y - pivotHead.height/2;
            return Math.hypot(dx,dy) <= pivotHead.width/2 + 1.4;
        }
        function overHardware(x,y) {
            const mast = mastForm.mapFromItem(radioSwitch,x,y);
            if (mast.x >= -2 && mast.x <= mastForm.width+2 && mast.y >= mastForm.headY-3
                    && mast.y <= mastForm.height+2) return true;
            const base = pivotHead.mapFromItem(radioSwitch,x,y);
            return base.x >= -1 && base.x <= 20 && base.y >= -4 && base.y <= pivotHead.height+4;
        }
        readonly property bool litHardware: (containsMouse && overHardware(mouseX,mouseY))
            || (pressed && (elbowGrab || shaftGrab))
        readonly property color interactionInk: pressed ? Colors.magenta : Colors.orange
        cursorShape: elbowGrab && pressed ? Qt.ClosedHandCursor
            : overElbow(mouseX,mouseY) ? Qt.OpenHandCursor : Qt.PointingHandCursor
        Accessible.role: Accessible.Button
        Accessible.name: "Show Hi-Fi internet access"
        Accessible.description: antenna.label
            + ". Middle-click for status, right-click to unplug. Drag the elbow to aim or the mast to telescope. Computer Wi-Fi is read-only here."
        Accessible.onPressAction: antenna.toggleStatus()
        Keys.onSpacePressed: event => { if (!event.isAutoRepeat) antenna.toggleStatus(); }
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) antenna.toggleStatus(); }
        Keys.onLeftPressed: event => { antenna.aimElbow(antenna.elbowSweep-2,antenna.elbowPitch); }
        Keys.onRightPressed: event => { antenna.aimElbow(antenna.elbowSweep+2,antenna.elbowPitch); }
        Keys.onUpPressed: event => { antenna.aimElbow(antenna.elbowSweep,antenna.elbowPitch-3); }
        Keys.onDownPressed: event => { antenna.aimElbow(antenna.elbowSweep,antenna.elbowPitch+3); }
        function shaftTravel(mouse) {
            return (mouse.x-pickup.x)*shaftAxis.x + (mouse.y-pickup.y)*shaftAxis.y;
        }
        function moveElbow(mouse) {
            const dx = mouse.x-pickup.x, dy = mouse.y-pickup.y;
            if (!dragCommitted && Math.hypot(dx,dy) < pivotThreshold) return;
            dragCommitted = true;
            consumedDrag = true;
            antenna.aimElbow(pickupSweep+dx*.55,pickupPitch+dy*.85);
        }
        onPressed: mouse => {
            pickup = Qt.point(mouse.x,mouse.y);
            dragCommitted = false;
            consumedDrag = false;
            pressKind = mouse.button;
            if (pressKind !== Qt.LeftButton) return;
            elbowGrab = overElbow(mouse.x,mouse.y);
            pickupSweep = antenna.elbowSweep;
            pickupPitch = antenna.elbowPitch;
            const grip = mastForm.mapFromItem(radioSwitch,mouse.x,mouse.y);
            shaftGrab = !elbowGrab && antenna.attachedToHiFi
                && grip.x >= -2 && grip.x <= mastForm.width+2
                && grip.y >= mastForm.headY-3 && grip.y <= 33;
            const tip = mastForm.mapToItem(radioSwitch,mastForm.width/2,0);
            const joint = mastForm.mapToItem(radioSwitch,mastForm.width/2,mastForm.height);
            const dx = tip.x-joint.x, dy = tip.y-joint.y, length = Math.hypot(dx,dy);
            if (length > 0) shaftAxis = Qt.point(dx/length,dy/length);
        }
        onPositionChanged: mouse => {
            if (!pressed) return;
            if (pressKind !== Qt.LeftButton) {
                if (Math.hypot(mouse.x-pickup.x,mouse.y-pickup.y) >= pivotThreshold)
                    consumedDrag = true;
                return;
            }
            if (elbowGrab) moveElbow(mouse);
            else if (shaftGrab && Math.abs(shaftTravel(mouse)) >= holdThreshold)
                consumedDrag = true;
        }
        onReleased: mouse => {
            if (elbowGrab) moveElbow(mouse);
            else if (shaftGrab && Math.abs(shaftTravel(mouse)) >= holdThreshold) {
                consumedDrag = true;
                antenna.setShaftRaised(shaftTravel(mouse) > 0);
            }
            elbowGrab = false;
            shaftGrab = false;
        }
        onCanceled: {
            elbowGrab = false;
            shaftGrab = false;
            dragCommitted = false;
            consumedDrag = false;
            pressKind = Qt.NoButton;
        }
        onClicked: mouse => {
            if (consumedDrag || !overHardware(mouse.x,mouse.y)) return;
            if (mouse.button === Qt.MiddleButton) antenna.toggleStatus();
            else if (mouse.button === Qt.RightButton) antenna.unplugAntenna();
        }

        Item {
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
            Rectangle {
                x: 34; y: 50; width: 6; height: 12; radius: 1.45
                border.color: "#201726"
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "#443B4A" }
                    GradientStop { position: .22; color: "#B4AEB8" }
                    GradientStop { position: .46; color: "#E0D9E1" }
                    GradientStop { position: .68; color: "#77707E" }
                    GradientStop { position: 1; color: "#2E2636" }
                }
                Rectangle {
                    x: .5; y: 1.8; width: 2; height: 8.4; radius: .8
                    color: "#2E2636"
                }
            }
            Item {
                // The wall ring above never moves. Pull the complete plug,
                // elbow and shaft out as one assembly, retaining mast state.
                anchors.fill: parent
                transform: Translate {
                    x: antenna.antennaSeated ? 0 : -4
                    Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                }
                // Round collar nut: pale, knurled and visibly seated in the rim.
                Rectangle {
                    x: 30; y: 52; width: 6.4; height: 8; radius: 1.55
                    border.color: "#776E7C"
                    gradient: Gradient {
                        GradientStop { position: 0; color: "#E0D9E1" }
                        GradientStop { position: .46; color: "#B4AEB8" }
                        GradientStop { position: 1; color: "#77707E" }
                    }
                    Repeater {
                        model: 3
                        Rectangle {
                            required property int index
                            x: 1.4 + index * 1.25; y: 1.2
                            width: .55; height: 5.6
                            color: "#827887"
                        }
                    }
                }
                // Short sleeve and L-elbow stay horizontal. Only the round
                // pivot carries the chrome mast and its ribbed lower grip.
                Rectangle {
                    x: 23; y: 53.35; width: 8.6; height: 5.3; radius: 1.3
                    border.color: "#524957"
                    gradient: Gradient {
                        GradientStop { position: 0; color: "#E0D9E1" }
                        GradientStop { position: .47; color: "#B4AEB8" }
                        GradientStop { position: 1; color: "#51485B" }
                    }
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
                    property real headY: antenna.shaftRaised ? 1 : 14
                    Behavior on headY { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    Rectangle {
                        x: 2.55; y: mastForm.headY + 3; width: 2.4; height: 24 - y; radius: .8
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: "#77707E" }
                            GradientStop { position: .49; color: "#F1E9EF" }
                            GradientStop { position: .7; color: "#E0D9E1" }
                            GradientStop { position: 1; color: "#8D8493" }
                        }
                    }
                    Rectangle {
                        x: 2.05; y: 21; width: 3.4; height: 9; radius: .75
                        border.color: "#877c8a"
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: "#77707E" }
                            GradientStop { position: .45; color: "#F1E9EF" }
                            GradientStop { position: 1; color: "#8D8493" }
                        }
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
                    Rectangle {
                        x: .85; y: mastForm.headY; width: 5.8; height: 2.05; radius: 1.025
                        gradient: Gradient {
                            GradientStop { position: 0; color: "#F1E9EF" }
                            GradientStop { position: 1; color: "#A79EAD" }
                        }
                    }
                    Rectangle {
                        x: 2.05; y: mastForm.headY + 1.65; width: 3.4; height: 1.65; radius: .55
                        color: "#AAA1AD"
                    }
                    Rectangle {
                        x: 2.6; y: mastForm.headY + 3.05; width: 2.3; height: .9; radius: .38
                        color: "#C9C0CD"
                    }
                    Shape {
                        x: .5; y: 27.6; width: 6.5; height: 10.1
                        ShapePath {
                            strokeWidth: .55; strokeColor: "#16051F"
                            fillGradient: LinearGradient {
                                x1: 0; y1: 0; x2: 6.5; y2: 0
                                GradientStop { position: 0; color: "#16051F" }
                                GradientStop { position: .45; color: "#472B56" }
                                GradientStop { position: 1; color: "#30153E" }
                            }
                            startX: 1.55; startY: 0
                            PathLine { x: 4.95; y: 0 }
                            PathQuad { x: 6.3; y: 10; controlX: 5.1; controlY: 5.6 }
                            PathLine { x: .2; y: 10 }
                            PathQuad { x: 1.55; y: 0; controlX: 1.4; controlY: 5.6 }
                        }
                        Repeater {
                            model: 5
                            Rectangle {
                                required property int index
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 1.45 + index * 1.55
                                width: 3.6 + index * .40; height: .8; radius: .35
                                color: "#16051F"
                                Rectangle {
                                    anchors.bottom: parent.bottom
                                    width: parent.width; height: .35; radius: .17
                                    color: "#6B5474"; opacity: .58
                                }
                            }
                        }
                    }
                    Rectangle {
                        objectName: "mediaDeckWifiNarrowGripCollar"
                        x: 1.55; y: 37.4; width: 4.4; height: 2.5
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: "#16051F" }
                            GradientStop { position: .45; color: "#472B56" }
                            GradientStop { position: 1; color: "#30153E" }
                        }
                    }
                    Rectangle {
                        objectName: "mediaDeckWifiLowerSilverSleeve"
                        // 15.1 units vs the ribbed grip's 10.1: both foreshorten
                        // around the same elbow without moving the case socket.
                        x: 1.55; y: 39.9; width: 4.4; height: 15.1; radius: .85
                        border.color: "#635869"
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: "#77707E" }
                            GradientStop { position: .46; color: "#E0D9E1" }
                            GradientStop { position: 1; color: "#958A98" }
                        }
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
            label: antenna.antennaSeated ? "UNPLUG" : "PLUG"
            labelPixelSize: 9; contentPadding: 1
            plasticMaterial: antenna.material
            activeFocusOnTab: visible && available
            Accessible.name: antenna.antennaSeated ? "Unplug the Hi-Fi antenna" : "Plug the Hi-Fi antenna into its collar"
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
