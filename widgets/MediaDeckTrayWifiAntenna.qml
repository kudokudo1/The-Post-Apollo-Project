import QtQuick
import QtQuick.Shapes
import Quickshell.Networking
import "../components"

Item {
    id: antenna
    objectName: "mediaDeckTrayWifiAntenna"
    required property bool controlsReady
    property Item controlsHost: null
    property var material: null
    property bool statusOpen: false
    // Wired only once the actual Hi-Fi request owners enforce this state.
    // Networking is *read-only* here: never set the computer's Wi-Fi.
    property bool enforcementReady: false
    property bool attachedToHiFi: false
    property bool ownedAccessReady: false
    property bool shaftRaised: false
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
    onControlsReadyChanged: if (!controlsReady) closeStatus()
    onControlsHostChanged: closeStatus()

    MouseArea {
        id: radioSwitch
        objectName: "mediaDeckTrayWifiSwitch"
        anchors.fill: parent
        enabled: antenna.controlsReady
        hoverEnabled: enabled
        activeFocusOnTab: enabled
        acceptedButtons: Qt.LeftButton
        preventStealing: true
        property real pickupY: 0
        property bool shaftGrab: false
        property bool draggedShaft: false
        readonly property real holdThreshold: Math.max(12, height*.14)
        cursorShape: Qt.PointingHandCursor
        Accessible.role: Accessible.Button
        Accessible.name: "Show Hi-Fi internet access"
        Accessible.description: antenna.label
            + ". Drag the mast up or down to control Hi-Fi access. Computer Wi-Fi is read-only here."
        Accessible.onPressAction: antenna.toggleStatus()
        Keys.onSpacePressed: event => { if (!event.isAutoRepeat) antenna.toggleStatus(); }
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) antenna.toggleStatus(); }
        onPressed: mouse => {
            pickupY = mouse.y;
            draggedShaft = false;
            const grip = mastForm.mapFromItem(radioSwitch, mouse.x, mouse.y);
            shaftGrab = antenna.attachedToHiFi && grip.x >= -2 && grip.x <= mastForm.width+2
                && grip.y >= mastForm.headY-3 && grip.y <= 33;
        }
        onPositionChanged: mouse => {
            if (pressed && shaftGrab && Math.abs(mouse.y-pickupY) >= holdThreshold)
                draggedShaft = true;
        }
        onReleased: mouse => {
            if (shaftGrab && Math.abs(mouse.y-pickupY) >= holdThreshold) {
                draggedShaft = true;
                antenna.setShaftRaised(mouse.y < pickupY);
            }
            shaftGrab = false;
        }
        onCanceled: { shaftGrab = false; draggedShaft = false; }
        onClicked: if (!draggedShaft) antenna.toggleStatus()

        Item {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: 40; height: 49
            transformOrigin: Item.Right
            scale: Math.min(radioSwitch.width / width, radioSwitch.height / height)
            // The collar is fixed to the straight sidewall. This is antenna
            // hardware only, not a registered USB or audio connection.
            Rectangle {
                x: 34; y: 35; width: 6; height: 12; radius: 1.45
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
                    x: 30; y: 37; width: 6.4; height: 8; radius: 1.55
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
                    x: 23; y: 38.35; width: 8.6; height: 5.3; radius: 1.3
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
                    x: 21.25; y: 1; width: 7.5; height: 40
                    transformOrigin: Item.Bottom
                    rotation: -9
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
                        x: .65; y: 37.1; width: 6.2; height: 3.1; radius: .85
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: "#77707E" }
                            GradientStop { position: .46; color: "#E0D9E1" }
                            GradientStop { position: 1; color: "#958A98" }
                        }
                    }
                }
                Rectangle {
                    x: 21.75; y: 37.75; width: 6.5; height: 6.5; radius: 3.25
                    color: "#CBC2CE"; border.color: "#807386"
                    Rectangle {
                        anchors.centerIn: parent
                        width: 3.2; height: .85; rotation: -24
                        color: "#534B5A"
                    }
                }
                Rectangle {
                    x: 29; y: 45.8
                    width: 2.25; height: 2.25; radius: width / 2
                    color: radioSwitch.pressed ? Colors.magenta
                        : radioSwitch.containsMouse || radioSwitch.activeFocus ? Colors.yellow
                        : antenna.enforcementReady && antenna.internetIntentEnabled ? Colors.cyan : "#796885"
                }
            }
        }
    }

    FocusScope {
        id: statusSheet
        objectName: "mediaDeckTrayWifiStatus"
        parent: antenna.controlsHost ?? antenna
        x: Math.round((parent.width-width)/2)
        y: 27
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
