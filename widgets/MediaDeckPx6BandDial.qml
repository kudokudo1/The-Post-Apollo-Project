import QtQuick
import "../components"

Item {
    id: dial
    required property int gain
    required property color accent
    required property string label
    required property bool inputAvailable
    signal edited(int value)
    readonly property int minGain: -18
    readonly property int maxGain: 18
    function request(value) {
        if (inputAvailable) edited(Math.max(minGain, Math.min(maxGain, Math.round(value))));
    }

    MediaDeckControlLight {
        id: ringLight
        available: dial.inputAvailable
        hovered: mouse.containsMouse
        held: mouse.pressed
    }
    readonly property real diameter: Math.floor(Math.min(width - 2, height - 2))
    Rectangle {
        anchors.centerIn: parent
        width: dial.diameter
        height: width
        radius: width / 2
        color: "#1c1522"
        objectName: "mediaDeckPx6BandDialRim"
        border.color: ringLight.rim("#7f6c86", dial.activeFocus ? .42 : .27)
        Rectangle {
            anchors.fill: parent
            anchors.margins: 2
            radius: width / 2
            gradient: Gradient {
                GradientStop { position: 0; color: "#65546e" }
                GradientStop { position: .54; color: "#413248" }
                GradientStop { position: 1; color: "#2e2335" }
            }
            Item {
                anchors.fill: parent
                rotation: dial.gain / dial.maxGain * 132
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 1
                    width: 2
                    height: Math.max(2, parent.height * .23)
                    radius: .6
                    color: dial.accent
                    opacity: dial.inputAvailable ? 1 : .42
                }
            }
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: dial.inputAvailable
        hoverEnabled: true
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        property point origin
        property int initial
        onPressed: event => {
            initial = dial.gain;
            origin = Qt.point(event.x, event.y);
            dial.forceActiveFocus(Qt.MouseFocusReason);
        }
        onPositionChanged: event => {
            if (pressed) dial.request(initial + ((event.x - origin.x) + (origin.y - event.y)) / 3);
        }
        onDoubleClicked: dial.request(0)
    }
    activeFocusOnTab: inputAvailable
    Keys.onUpPressed: request(gain + 1)
    Keys.onRightPressed: request(gain + 1)
    Keys.onDownPressed: request(gain - 1)
    Keys.onLeftPressed: request(gain - 1)
    Keys.onPressed: event => { if (event.key === Qt.Key_Home) { request(0); event.accepted = true; } }
    Accessible.role: Accessible.Dial
    Accessible.name: label
    Accessible.description: gain + " dB, preset only; audio unchanged."
    Accessible.onIncreaseAction: request(gain + 1)
    Accessible.onDecreaseAction: request(gain - 1)
}
