import QtQuick

// A transparent lid on a fixed upper hinge. The X-axis rotation raises
// the front edge while leaving the two hinge barrels on the chassis.
Item {
    id: door
    property real angle: 0
    property bool fittedToCassette: false
    property bool flatPane: false
    property real flatPaneWidth: 244
    // Display-safe coordinates on the actual moving pane, not a second
    // panel. The hinge and lower grip are outside this usable rectangle.
    readonly property rect paneAperture: Qt.rect(4, 3,
        Math.max(0, face.width - 8), Math.max(0, face.height - 9))
    property color plastic: "#211B29"
    property color edge: "#584363"
    property color highlight: "#907B9D"
    property color ink: "#55CFCA"
    implicitWidth: 280
    implicitHeight: 165
    property real hingeY: 9
    readonly property alias lidFace: face
    readonly property alias panePaintItem: panePaintAperture

    Item {
        id: face
        objectName: "mediaCassetteClearLid"
        x: door.flatPane ? 130 - width / 2 : door.fittedToCassette ? 15 : 8
        y: door.hingeY
        width: door.flatPane ? door.flatPaneWidth : door.fittedToCassette ? 230 : 254
        height: door.flatPane ? 159 - door.hingeY : door.fittedToCassette ? 151 - door.hingeY : 148
        transform: Rotation {
            origin.x: face.width / 2; origin.y: 0
            axis.x: 1; axis.y: 0; axis.z: 0
            // Positive X rotation brings the free edge toward the viewer first.
            angle: door.angle
        }

        // One smoked graphite plane on the fitted deck. The fine gasket
        // belongs to its edge; there's no secondary panel over the tape.
        Rectangle {
            objectName: "mediaCassetteCoverPane"
            visible: door.fittedToCassette
            anchors.fill: parent
            radius: 4
            gradient: Gradient {
                GradientStop { position: 0; color: door.flatPane ? "#AB242A35" : "#C5293038" }
                GradientStop { position: 1; color: door.flatPane ? "#B51D222C" : "#D423282E" }
            }
            border.color: "#1A1D23"
            border.width: door.flatPane ? 1 : 2
            Rectangle {
                anchors.fill: parent
                visible: !door.flatPane
                anchors.margins: 1.1
                radius: 3
                color: "transparent"
                border.width: 0.65
                border.color: "#41656F79"
            }
        }

        // Standalone cassette views keep their original clear lid.
        Item {
            visible: !door.fittedToCassette
            anchors.fill: parent
            Rectangle {
                anchors.fill: parent; radius: 6
                gradient: Gradient {
                    GradientStop { position: 0; color: "#27DCF3FA" }
                    GradientStop { position: 0.35; color: "#0755CFCA" }
                    GradientStop { position: 1; color: "#1B907B9D" }
                }
                border.color: door.edge; border.width: 3
            }
            Rectangle {
                anchors.fill: parent; anchors.margins: 4; radius: 3
                color: "transparent"; border.color: Qt.alpha(door.ink, 0.55); border.width: 0.8
            }
            Rectangle {
                x: 10; y: 9; width: 69; height: 1.2
                color: Qt.alpha("#DCF3FA", 0.62)
            }
            Rectangle {
                x: 10; y: 10; width: 1; height: 13
                color: Qt.alpha("#DCF3FA", 0.45)
            }
            Rectangle {
                x: parent.width - 62; y: parent.height - 10; width: 52; height: 1
                color: Qt.alpha(door.ink, 0.44)
            }
        }
        Item {
            id: panePaintAperture
            objectName: "mediaCassetteFlatPaneAperture"
            x: door.paneAperture.x; y: door.paneAperture.y
            width: door.paneAperture.width; height: door.paneAperture.height
            visible: door.flatPane && door.angle < 0.5
            clip: true
        }
        Rectangle {
            x: (parent.width - width) / 2; y: parent.height - height
            width: door.flatPane ? 58 : 48; height: door.flatPane ? 3.5 : 7; radius: door.flatPane ? 0.8 : 2
            color: door.fittedToCassette ? "#303137" : door.plastic
            border.color: door.fittedToCassette ? "#54545D" : door.highlight
            border.width: 0.8
            Rectangle {
                anchors.centerIn: parent; width: 19; height: 1
                color: door.fittedToCassette ? "#737781" : Qt.alpha(door.ink, 0.8)
            }
        }
    }
    // Fixed hinge hardware doesn't move with the clear cover.
    Repeater {
        model: [32, 213]
        delegate: Rectangle {
            required property int modelData
            x: modelData; y: door.hingeY - 4; width: 25; height: 8; radius: 3
            gradient: Gradient {
                GradientStop { position: 0; color: door.highlight }
                GradientStop { position: 0.48; color: door.edge }
                GradientStop { position: 1; color: door.plastic }
            }
            border.color: door.edge; border.width: 0.8
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                x: 3; width: parent.width - 6; height: 1
                color: Qt.alpha("#DCF3FA", 0.48)
            }
        }
    }
}
