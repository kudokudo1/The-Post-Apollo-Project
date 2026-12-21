import QtQuick

// A transparent lid on a fixed upper hinge. The X-axis rotation raises
// the front edge while leaving the two hinge barrels on the chassis.
Item {
    id: door
    property real angle: 0
    property bool fittedToCassette: false
    property color plastic: "#211B29"
    property color edge: "#584363"
    property color highlight: "#907B9D"
    property color ink: "#55CFCA"
    implicitWidth: 280
    implicitHeight: 165
    property real hingeY: 9
    readonly property alias lidFace: face

    Item {
        id: face
        objectName: "mediaCassetteClearLid"
        x: door.fittedToCassette ? 15 : 8
        y: door.hingeY
        width: door.fittedToCassette ? 230 : 254
        height: door.fittedToCassette ? 151 - door.hingeY : 148
        transform: Rotation {
            origin.x: face.width / 2; origin.y: 0
            axis.x: 1; axis.y: 0; axis.z: 0
            // Positive X rotation brings the free edge toward the viewer first.
            angle: door.angle
        }

        // The fitted deck lid is a molded smoked cover, not a second
        // display. Its uninterrupted dark pane still shows the seated tape.
        // Standalone cassette views keep their original clear lid finish.
        Rectangle {
            objectName: "mediaCassetteCoverPane"
            anchors.fill: parent; radius: 6
            gradient: Gradient {
                GradientStop {
                    position: 0
                    color: door.fittedToCassette ? Qt.alpha(Qt.tint("#172229", Qt.alpha(door.highlight, .12)), .64) : "#27DCF3FA"
                }
                GradientStop {
                    position: .35
                    color: door.fittedToCassette ? Qt.alpha("#10171d", .45) : "#0755CFCA"
                }
                GradientStop {
                    position: 1
                    color: door.fittedToCassette ? Qt.alpha("#171320", .61) : "#1B907B9D"
                }
            }
            border.color: door.fittedToCassette ? Qt.darker(door.edge, 1.43) : door.edge
            border.width: door.fittedToCassette ? 9 : 3
        }
        Rectangle {
            visible: door.fittedToCassette
            anchors.fill: parent; anchors.margins: 2; radius: 5
            color: "transparent"
            border.color: Qt.alpha(door.highlight, .30)
            border.width: .85
        }
        Rectangle {
            anchors.fill: parent; anchors.margins: door.fittedToCassette ? 9 : 4; radius: 3
            color: "transparent"
            border.color: door.fittedToCassette ? Qt.alpha(door.highlight, .41) : Qt.alpha(door.ink, .55)
            border.width: .8
        }
        Rectangle {
            x: 10; y: 9
            width: door.fittedToCassette ? parent.width - 20 : 69
            height: 1.2
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.alpha("#DCF3FA", door.fittedToCassette ? .34 : .62) }
                GradientStop { position: .48; color: Qt.alpha("#DCF3FA", door.fittedToCassette ? .12 : .62) }
                GradientStop { position: 1; color: Qt.alpha("#DCF3FA", door.fittedToCassette ? .07 : .62) }
            }
        }
        Rectangle {
            x: 10; y: 10; width: 1; height: 13
            color: Qt.alpha("#DCF3FA", door.fittedToCassette ? .26 : .45)
        }
        Rectangle {
            x: parent.width - 62; y: parent.height - 10; width: 52; height: 1
            color: Qt.alpha(door.ink, door.fittedToCassette ? .27 : .44)
        }
        Rectangle {
            x: (parent.width - width) / 2; y: parent.height - 7
            width: 48; height: 7; radius: 2
            color: door.plastic; border.color: door.highlight; border.width: 0.8
            Rectangle {
                anchors.centerIn: parent; width: 19; height: 1
                color: Qt.alpha(door.ink, 0.8)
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
