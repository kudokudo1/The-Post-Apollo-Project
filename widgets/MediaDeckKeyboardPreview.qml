import QtQuick
import "../components"

// This is a visual instrument face. Only the physical note caps accept
// input; the screen is a preview label/readout and neither dials nor
// auxiliary hardware claim audio, recording or MIDI functionality.
Item {
    id: bed
    objectName: "mediaDeckKeyboardBed"
    property var material
    property var lighting
    property color cyan: "#55cfca"
    property string heldNote: ""
    readonly property int whiteCount: 14

    Item {
        id: face
        width: 840; height: 300
        scale: bed.width / width
        transformOrigin: Item.TopLeft
        Rectangle {
            anchors.fill: parent
            radius: 16
            border.color: "#aaa5ae"
            border.width: 2
            gradient: Gradient {
                GradientStop { position: 0; color: "#e5e1e4" }
                GradientStop { position: .62; color: "#bcb6c1" }
                GradientStop { position: 1; color: "#8f8899" }
            }
        }
        Rectangle {
            x: 8; y: 8; width: 824; height: 284; radius: 10
            color: "#2a2431"; border.color: "#756978"
        }

        // Upper control bank: grille, unpowered-looking screen, and four
        // stationary encoders. They are artwork, not hit areas.
        Rectangle {
            x: 17; y: 16; width: 100; height: 80; radius: 7
            color: "#c3bdc5"; border.color: "#918896"
            Repeater {
                model: 81
                delegate: Rectangle {
                    required property int index
                    readonly property int dx: index % 9 - 4
                    readonly property int dy: Math.floor(index / 9) - 4
                    visible: dx * dx + dy * dy <= 19
                    x: 47 + 7 * dx; y: 37 + 7 * dy
                    width: 5; height: 5; radius: 3
                    color: "#302838"
                }
            }
        }
        Rectangle {
            x: 126; y: 16; width: 232; height: 80; radius: 8
            color: "#121019"; border.width: 2; border.color: "#64566d"
            GohuText {
                x: 13; y: 11; text: "APOLLO // KEYS"; font.pixelSize: 16
                color: bed.cyan
            }
            GohuText {
                x: 13; y: 41; text: bed.heldNote ? "NOTE  " + bed.heldNote : "VISUAL PREVIEW"
                font.pixelSize: 15
                color: bed.heldNote ? "#d786d6" : "#a297aa"
            }
        }
        Repeater {
            model: ["#34456e","#b38f53","#65666d","#c47346"]
            delegate: Rectangle {
                id: dialPocket
                required property int index
                required property color modelData
                x: 369 + index * 115; y: 16; width: 108; height: 80
                radius: 7; color: "#beb8c1"; border.color: "#8f8595"
                Rectangle { x: 24; y: 12; width: 62; height: 62; radius: 31; color: "#8d8292" }
                Rectangle {
                    x: 22; y: 9; width: 62; height: 62; radius: 31
                    border.color: "#918895"; border.width: 1.4
                    gradient: Gradient {
                        GradientStop { position: 0; color: "#e6e0e4" }
                        GradientStop { position: 1; color: "#a9a0ad" }
                    }
                    Rectangle {
                        anchors.centerIn: parent
                        width: 26; height: width; radius: 13
                        color: dialPocket.modelData
                        border.color: Qt.darker(dialPocket.modelData, 1.35)
                    }
                }
            }
        }

        // Discrete shallow caps and the idle left bank are deliberately
        // unlit/unlabeled: neither is wired to a function.
        Repeater {
            model: 17
            delegate: Rectangle {
                required property int index
                x: 17 + 47.5 * index; y: 104; width: 41; height: 32; radius: 7
                color: "#b7afb9"; border.color: "#8d8291"
                Rectangle { x: 5; y: 4; width: parent.width - 10; height: 20; radius: 7; color: "#c9c0c7" }
            }
        }
        Repeater {
            model: 9
            delegate: Rectangle {
                required property int index
                x: 17 + index % 3 * 44; y: 146 + Math.floor(index/3) * 46
                width: 38; height: 40; radius: 7
                color: "#aaa0af"; border.color: "#817486"
                Rectangle { x: 5; y: 4; width: parent.width - 10; height: 28; radius: 8; color: "#bcb1bd" }
            }
        }
        Item {
            x: 153; y: 146; width: 670; height: 132
            readonly property real pitch: width / bed.whiteCount
            readonly property var notes: ["C","D","E","F","G","A","B"]
            Repeater {
                model: bed.whiteCount
                delegate: KeyCap {
                    required property int index
                    x: index * parent.pitch + 2; y: 42
                    width: parent.pitch - 4; height: 90
                    label: parent.notes[index % 7] + (3 + Math.floor(index / 7))
                    accidental: false
                    stamped: index % 7 === 0
                }
            }
            Repeater {
                model: [0,1,3,4,5,7,8,10,11,12]
                delegate: KeyCap {
                    required property int modelData
                    x: (modelData + 1) * parent.pitch - width / 2; y: 1
                    width: 34; height: 34
                    label: parent.notes[modelData % 7] + " sharp " + (3 + Math.floor(modelData / 7))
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
        onHeldChanged: {
            if (held) bed.heldNote = label;
            else if (bed.heldNote === label) bed.heldNote = "";
        }
        MouseArea { id: press; anchors.fill: parent; acceptedButtons: Qt.LeftButton; cursorShape: Qt.PointingHandCursor }
        HoverHandler { id: hover; blocking: true }
        Rectangle {
            anchors.fill: parent
            radius: key.accidental ? width / 2 : 12
            color: key.accidental ? "#887e8a" : "#877d8a"
        }
        Rectangle {
            x: 1; y: key.held ? 3 : 0
            width: key.width-2; height: key.height-y-(key.held ? 1 : 4)
            radius: key.accidental ? width / 2 : 12
            border.width: 1.5
            border.color: key.held ? "#c74ec7" : hover.hovered ? "#ed981a" : key.accidental ? "#706477" : "#b7aebb"
            gradient: Gradient {
                GradientStop { position: 0; color: key.accidental ? "#53475e" : "#f2eef0" }
                GradientStop { position: .7; color: key.accidental ? "#261f2e" : "#ded7d9" }
                GradientStop { position: 1; color: key.accidental ? "#181420" : "#c7bdc5" }
            }
            GohuText {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 7
                visible: key.stamped
                text: key.label
                color: "#554959"
                font.pixelSize: 11
            }
            Behavior on y { NumberAnimation { duration: 62; easing.type: Easing.OutCubic } }
        }
    }
}
