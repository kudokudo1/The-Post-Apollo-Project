import QtQuick
import QtQuick.Shapes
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
        id: ring
        objectName: "mediaDeckPx6BandDialRim"
        anchors.centerIn: parent
        width: dial.diameter
        height: width
        radius: width / 2
        color: "#1c1522"
        border.color: ringLight.rim("#7f6c86", dial.activeFocus ? .42 : .27)

        // The short cylindrical shoulder is visibly below its flat top.
        Rectangle {
            objectName: "mediaDeckPx6BandDialShoulder"
            x: 1.25
            y: 1.60
            width: Math.max(0, ring.width - 2.5)
            height: width
            radius: width / 2
            gradient: Gradient {
                GradientStop { position: 0; color: "#746878" }
                GradientStop { position: .48; color: "#4b424f" }
                GradientStop { position: 1; color: "#29212f" }
            }
        }
        Rectangle {
            id: flatCap
            objectName: "mediaDeckPx6BandDialFace"
            x: 1.75
            y: 1.35
            width: Math.max(0, ring.width - 3.50)
            height: width
            radius: width / 2
            border.color: "#817687"
            border.width: .6
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "#514756" }
                GradientStop { position: .70; color: "#5e5463" }
                GradientStop { position: 1; color: "#635968" }
            }
            PlasticGrain {
                anchors.fill: parent
                anchors.margins: .65
                circularClip: true
                density: .10
                strength: .12
                mottleStrength: .018
            }
            Shape {
                id: marker
                objectName: "mediaDeckPx6BandDialIndexInk"
                anchors.fill: parent
                rotation: dial.gain / dial.maxGain * 132
                opacity: dial.inputAvailable ? 1 : .42

                readonly property real center: width / 2
                readonly property real dotRadius: Math.max(1.325, width * .215)
                readonly property real stemHalf: Math.max(.62, width * .067)
                readonly property real stemTop: Math.max(.64, height * .074)
                readonly property real joinY: height / 2
                    - Math.sqrt(dotRadius * dotRadius - stemHalf * stemHalf)

                // One contour, one ink: the stem opens straight into the
                // circle, with no transverse stroke or dark center between them.
                ShapePath {
                    fillColor: dial.accent
                    strokeWidth: -1
                    startX: marker.center - marker.stemHalf
                    startY: marker.stemTop
                    PathLine { x: marker.center - marker.stemHalf; y: marker.joinY }
                    PathArc {
                        x: marker.center + marker.stemHalf
                        y: marker.joinY
                        radiusX: marker.dotRadius
                        radiusY: marker.dotRadius
                        useLargeArc: true
                        direction: PathArc.Counterclockwise
                    }
                    PathLine { x: marker.center + marker.stemHalf; y: marker.stemTop }
                    PathLine { x: marker.center - marker.stemHalf; y: marker.stemTop }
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
