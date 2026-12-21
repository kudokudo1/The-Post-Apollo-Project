import QtQuick
import QtQuick.Shapes
import Quickshell.Networking
import "../components"

Item {
    id: antenna
    objectName: "mediaDeckTrayWifiAntenna"
    required property bool controlsReady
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

    MouseArea {
        id: radioSwitch
        objectName: "mediaDeckTrayWifiSwitch"
        anchors.fill: parent
        enabled: antenna.controlsReady
        hoverEnabled: enabled
        activeFocusOnTab: enabled && antenna.available && antenna.requestedState === null
        acceptedButtons: Qt.LeftButton
        cursorShape: antenna.available ? Qt.PointingHandCursor : Qt.ArrowCursor
        Accessible.role: Accessible.CheckBox
        Accessible.checked: antenna.powered
        Accessible.name: "Computer Wi-Fi"
        Accessible.description: antenna.label + ". This switch changes Wi-Fi for all apps; it does not change Ethernet."
        Accessible.onPressAction: antenna.requestToggle()
        Keys.onSpacePressed: event => { if (!event.isAutoRepeat) antenna.requestToggle(); }
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) antenna.requestToggle(); }
        onClicked: antenna.requestToggle()

        Item {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: 40; height: 38
            transformOrigin: Item.Right
            scale: Math.min(1, radioSwitch.width / width)
            // The collar is fixed to the straight sidewall. This is antenna
            // hardware only, not a registered USB or audio connection.
            Rectangle {
                x: 34; y: 24; width: 6; height: 12; radius: 1.45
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
            // Round collar nut: pale, knurled and visibly seated in the rim.
            Rectangle {
                x: 30; y: 26; width: 6.4; height: 8; radius: 1.55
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
                x: 24; y: 27.35; width: 7.6; height: 5.3; radius: 1.3
                border.color: "#524957"
                gradient: Gradient {
                    GradientStop { position: 0; color: "#E0D9E1" }
                    GradientStop { position: .47; color: "#B4AEB8" }
                    GradientStop { position: 1; color: "#51485B" }
                }
            }
            Item {
                x: 21.25; y: 3; width: 7.5; height: 27
                transformOrigin: Item.Bottom
                rotation: antenna.powered ? -9 : -67
                Behavior on rotation { NumberAnimation { duration: 135; easing.type: Easing.OutCubic } }
                // Long, smooth chrome uninterrupted between the small tip
                // neck and the grip. The round flat disc is wider than both.
                Rectangle {
                    x: 2.45; y: 3; width: 2.6; height: 14.8; radius: .8
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: "#77707E" }
                        GradientStop { position: .49; color: "#F1E9EF" }
                        GradientStop { position: .7; color: "#E0D9E1" }
                        GradientStop { position: 1; color: "#8D8493" }
                    }
                }
                Rectangle {
                    x: .85; y: .1; width: 5.8; height: 2.05; radius: 1.025
                    gradient: Gradient {
                        GradientStop { position: 0; color: "#F1E9EF" }
                        GradientStop { position: 1; color: "#A79EAD" }
                    }
                }
                Rectangle {
                    x: 2.05; y: 1.65; width: 3.4; height: 1.65; radius: .55
                    color: "#AAA1AD"
                }
                Rectangle {
                    x: 2.6; y: 3.05; width: 2.3; height: .9; radius: .38
                    color: "#C9C0CD"
                }
                Shape {
                    x: .5; y: 16.2; width: 6.5; height: 7.9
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
                        PathQuad { x: 6.3; y: 7.6; controlX: 5.1; controlY: 4.3 }
                        PathLine { x: .2; y: 7.6 }
                        PathQuad { x: 1.55; y: 0; controlX: 1.4; controlY: 4.3 }
                    }
                    Repeater {
                        model: 4
                        Rectangle {
                            required property int index
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 1.45 + index * 1.35
                            width: 3.6 + index * .48; height: .8; radius: .35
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
                    x: .65; y: 23.4; width: 6.2; height: 3.65; radius: .85
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: "#77707E" }
                        GradientStop { position: .46; color: "#E0D9E1" }
                        GradientStop { position: 1; color: "#958A98" }
                    }
                }
            }
            Rectangle {
                x: 21.75; y: 26.75; width: 6.5; height: 6.5; radius: 3.25
                color: "#CBC2CE"; border.color: "#807386"
                Rectangle {
                    anchors.centerIn: parent
                    width: 3.2; height: .85; rotation: -24
                    color: "#534B5A"
                }
            }
            Rectangle {
                x: 29; y: 34.8
                width: 2.25; height: 2.25; radius: width / 2
                color: radioSwitch.pressed ? Colors.magenta
                    : radioSwitch.containsMouse || radioSwitch.activeFocus ? Colors.yellow
                    : antenna.connected ? Colors.cyan : antenna.powered ? Colors.orange : "#796885"
            }
        }
    }
}
