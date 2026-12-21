import QtQuick
import QtQuick.Shapes
import Quickshell.Networking
import "../components"

Item {
    id: antenna
    objectName: "mediaDeckTrayWifiAntenna"
    required property bool controlsReady
    required property var material
    // One authority shared with the Network dock and Apollo Hub. Injectable
    // for private native tests; no shell fallback or per-panel radio state.
    property var radio: Networking
    readonly property bool managed: radio?.backend === NetworkBackendType.NetworkManager
    readonly property bool powered: managed && radio.wifiEnabled
    readonly property bool hardwareEnabled: managed && radio.wifiHardwareEnabled
    readonly property var adapter: managed
        ? radio.devices?.values?.find(device => device.type === DeviceType.Wifi) ?? null : null
    readonly property bool connected: powered
        && !!adapter?.networks?.values?.find(network => network.connected)
    readonly property bool available: managed && !!adapter && (powered || hardwareEnabled)
    property var requestedState: null
    property bool requestFailed: false
    readonly property string label: requestedState !== null ? "WI-FI WAIT"
        : requestFailed ? "NO CHANGE"
        : !managed || !adapter ? "NO WI-FI"
        : !hardwareEnabled ? "BLOCKED"
        : !powered ? "WI-FI OFF" : connected ? "WI-FI LINK" : "WI-FI ON"
    function requestToggle() {
        if (!controlsReady || !available || requestedState !== null) return;
        requestFailed = false;
        requestedState = !powered;
        waitForRadio.restart();
        radio.wifiEnabled = requestedState;
    }
    onPoweredChanged: {
        if (requestedState !== null && powered === requestedState) {
            requestedState = null;
            waitForRadio.stop();
        }
        requestFailed = false;
    }
    onRadioChanged: {
        requestedState = null;
        requestFailed = false;
        waitForRadio.stop();
    }
    Timer {
        id: waitForRadio
        interval: 2500
        onTriggered: {
            antenna.requestedState = null;
            antenna.requestFailed = true;
        }
    }

    ActionButton {
        id: radioSwitch
        objectName: "mediaDeckTrayWifiSwitch"
        anchors.fill: parent
        plasticMaterial: antenna.material
        showLabel: false
        available: antenna.available && antenna.requestedState === null
        interactive: available && antenna.controlsReady
        hoverWhenUnavailable: true
        activeFocusOnTab: interactive
        acceptedButtons: Qt.LeftButton
        accentColor: antenna.requestFailed ? Colors.orange : antenna.powered ? Colors.cyan : "#898390"
        Accessible.role: Accessible.CheckBox
        Accessible.checked: antenna.powered
        Accessible.name: "Computer Wi-Fi"
        Accessible.description: antenna.label + ". This switch changes Wi-Fi for all apps; it does not change Ethernet."
        Accessible.onPressAction: antenna.requestToggle()
        Keys.onSpacePressed: event => { if (!event.isAutoRepeat) antenna.requestToggle(); }
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) antenna.requestToggle(); }
        onTriggered: antenna.requestToggle()

        GohuText {
            id: label
            x: 5; width: parent.width - 33
            anchors.verticalCenter: parent.verticalCenter
            text: antenna.label
            font.pixelSize: 8
            color: radioSwitch.pressed || radioSwitch.hovered ? Colors.black : radioSwitch.accentColor
            elide: Text.ElideRight
        }
        Item {
            anchors.right: parent.right
            anchors.rightMargin: 4
            anchors.verticalCenter: parent.verticalCenter
            width: 23; height: 17
            // Fixed socket, round knurled connector and the separate screw hinge. Only
            // the telescoping rod rotates on the pivot; it is never a drag grab.
            Rectangle {
                x: 1; y: 10; width: 8; height: 6; radius: 1.75
                color: "#17131c"; border.color: "#706575"
            }
            Rectangle {
                x: 3; y: 10.5; width: 7; height: 5.1; radius: 1.6
                gradient: Gradient {
                    orientation: Gradient.Vertical
                    GradientStop { position: 0; color: "#ddd5e0" }
                    GradientStop { position: .44; color: "#aaa1ae" }
                    GradientStop { position: 1; color: "#554f5e" }
                }
                Repeater {
                    model: 3
                    Rectangle {
                        required property int index
                        x: 1.1 + index * 1.45; y: .65
                        width: .55; height: 3
                        color: "#7f7683"
                    }
                }
            }
            Item {
                x: 9; y: .25; width: 4; height: 12.75
                transformOrigin: Item.Bottom
                rotation: antenna.powered ? 9 : 73
                Behavior on rotation { NumberAnimation { duration: 135; easing.type: Easing.OutCubic } }
                Rectangle {
                    x: .72; y: 2.7; width: 2.56; height: 5.5; radius: .8
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: "#8a8490" }
                        GradientStop { position: .55; color: "#f0e8ee" }
                        GradientStop { position: 1; color: "#a29aa6" }
                    }
                }
                Rectangle {
                    x: .15; y: -.1; width: 3.7; height: 1.8; radius: .9
                    gradient: Gradient {
                        GradientStop { position: 0; color: "#f1e8ef" }
                        GradientStop { position: 1; color: "#a79ead" }
                    }
                }
                Rectangle {
                    x: .83; y: 1.28; width: 2.35; height: 1.4; radius: .55
                    color: "#aaa1ad"
                }
                Rectangle {
                    x: 1.05; y: 2.5; width: 1.9; height: 1.2; radius: .45
                    color: "#c9c0cd"
                }
                Shape {
                    x: 0; y: 6.3; width: 4; height: 4
                    ShapePath {
                        strokeWidth: .35; strokeColor: "#16051F"
                        // Same shell finish as hifi-underbody-jack.svg and the USB-C plug housing.
                        fillGradient: LinearGradient {
                            x1: 0; y1: 0; x2: 4; y2: 0
                            GradientStop { position: 0; color: "#16051F" }
                            GradientStop { position: .45; color: "#472B56" }
                            GradientStop { position: 1; color: "#30153E" }
                        }
                        startX: 1; startY: 0
                        PathLine { x: 3; y: 0 }
                        PathLine { x: 3.9; y: 4 }
                        PathLine { x: .1; y: 4 }
                        PathLine { x: 1; y: 0 }
                    }
                    Rectangle { x: 1.1; y: 1.15; width: 1.8; height: .45; color: "#472B56" }
                    Rectangle { x: .7; y: 2.35; width: 2.6; height: .5; color: "#30153E" }
                    Rectangle { x: .45; y: 3.25; width: 3.1; height: .5; color: "#472B56" }
                }
                Rectangle {
                    x: .12; y: 10.2; width: 3.76; height: 2.55; radius: .73
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: "#7c7481" }
                        GradientStop { position: .45; color: "#e7dfe7" }
                        GradientStop { position: 1; color: "#958a98" }
                    }
                }
            }
            Rectangle {
                x: 8.7; y: 10.5; width: 4.6; height: 4.6; radius: 2.3
                color: "#cbc2ce"; border.color: "#807386"
                Rectangle {
                    anchors.centerIn: parent
                    width: 2; height: .65; rotation: -24
                    color: "#534b5a"
                }
            }
            Rectangle {
                x: 17; y: 11
                width: 3; height: 3; radius: 1.5
                color: antenna.connected ? Colors.cyan : antenna.powered ? Colors.orange : "#453d4a"
            }
        }
    }
}
