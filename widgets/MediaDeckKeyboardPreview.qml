import QtQuick
import "../components"

// A physical preview. Key presses only move this keybed's caps; the
// instrument engine, MIDI and audio connections are intentionally absent.
Item {
    id: bed
    objectName: "mediaDeckKeyboardBed"
    property var material
    property var lighting
    property color cyan: "#55cfca"
    readonly property int whiteCount: 14

    PlasticTopDeck {
        anchors.fill: parent
        straightCornerCut: 8
        plastic: bed.material?.base ?? "#211b29"
        plasticEdge: bed.material?.edge ?? "#584363"
        plasticHighlight: bed.material?.highlight ?? "#907b9d"
        recessShadow: bed.material?.recess ?? "#0b0610"
        sceneLight: bed.lighting
    }

    GohuText {
        x: 11
        y: 4
        height: 12
        text: "KEYBOARD"
        color: bed.cyan
        font.pixelSize: 9
    }
    GohuText {
        anchors.right: parent.right
        anchors.rightMargin: 11
        y: 4
        height: 12
        text: "PREVIEW"
        color: Qt.alpha(bed.material?.highlight ?? "#907b9d", .8)
        font.pixelSize: 9
    }

    Rectangle {
        id: keyWell
        anchors { left: parent.left; right: parent.right; top: parent.top; bottom: parent.bottom }
        anchors.leftMargin: 8
        anchors.rightMargin: 8
        anchors.topMargin: 19
        anchors.bottomMargin: 8
        color: "#0d0a12"
        border.color: bed.material?.edge ?? "#584363"
        radius: 4
        property real pitch: (width - 10) / bed.whiteCount
        readonly property var notes: ["C", "D", "E", "F", "G", "A", "B"]

        Item {
            x: 5; y: 4; width: parent.width - 10; height: parent.height - 8

            Repeater {
                model: bed.whiteCount
                delegate: KeyCap {
                    required property int index
                    x: index * keyWell.pitch + 1
                    y: 0
                    width: Math.max(0, keyWell.pitch - 2)
                    height: parent.height
                    label: keyWell.notes[index % 7] + (3 + Math.floor(index / 7))
                    accidental: false
                    stamped: index % 7 === 0
                }
            }
            Repeater {
                model: [0, 1, 3, 4, 5, 7, 8, 10, 11, 12]
                delegate: KeyCap {
                    required property int modelData
                    z: 1
                    x: (modelData + 1) * keyWell.pitch - width / 2
                    y: 0
                    width: keyWell.pitch * .62
                    height: Math.round(parent.height * .60)
                    label: keyWell.notes[modelData % 7] + " sharp " + (3 + Math.floor(modelData / 7))
                    accidental: true
                }
            }
        }
    }

    component KeyCap: Item {
        id: key
        required property string label
        required property bool accidental
        property bool stamped: false
        readonly property bool held: press.pressed
        objectName: "mediaDeckKeyboardKey " + label
        Accessible.role: Accessible.Button
        Accessible.name: label + " piano key, visual preview"
        MouseArea {
            id: press
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            cursorShape: Qt.PointingHandCursor
        }
        HoverHandler {
            id: hover
            blocking: true
        }
        Rectangle {
            anchors.fill: parent
            radius: 3
            color: "#100e16"
        }
        Rectangle {
            x: 1
            y: key.held ? 3 : 0
            width: key.width - 2
            height: Math.max(0, key.height - y - (key.held ? 1 : 3))
            radius: 3
            border.width: 1
            border.color: key.held ? "#c74ec7" : hover.hovered ? "#ed981a" : key.accidental ? "#50445b" : "#a59aa5"
            gradient: Gradient {
                GradientStop { position: 0; color: key.accidental ? "#2A202E" : "#AFA8AE" }
                GradientStop { position: .21; color: key.accidental ? "#3A3042" : "#E2DCE0" }
                GradientStop { position: 1; color: key.accidental ? "#19151F" : "#C0B6BC" }
            }
            GohuText {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 3
                visible: key.stamped && parent.width >= 13
                text: key.label
                color: "#403747"
                font.pixelSize: 8
            }
            Behavior on y { NumberAnimation { duration: 62; easing.type: Easing.OutCubic } }
        }
    }
}
