import QtQuick

// 280 × 165 is the approved cassette SVG coordinate plane.
// Mechanical pins register to the artwork, not to the surrounding widget.
Item {
    id: transport
    readonly property var reelCenters: [79, 181]
    readonly property real reelY: 72
    readonly property var locatingCenters: [73, 187]
    readonly property real locatingY: 140
    property color plastic: "#211B29"
    property color edge: "#584363"
    property color highlight: "#907B9D"
    property color recess: "#0B0610"
    property bool engaged: false
    property bool showsStandaloneTray: true
    property bool showLocatingPosts: true
    implicitWidth: 280
    implicitHeight: 165

    Rectangle {
        visible: transport.showsStandaloneTray
        anchors.fill: parent
        radius: 5
        color: transport.recess
        border.color: transport.edge
        border.width: 1
    }
    // Outer retaining wall and inset tray, sized to the cassette case
    // (x18..253, y17..148), leaving actual clearance around its outline.
    Rectangle {
        visible: transport.showsStandaloneTray
        x: 10; y: 9; width: 250; height: 149; radius: 7
        color: transport.plastic
        border.color: transport.highlight
        border.width: 1
        Rectangle {
            anchors.fill: parent; anchors.margins: 4
            radius: 4
            color: transport.recess
            border.color: transport.edge
            border.width: 1
        }
    }
    Rectangle {
        visible: transport.showsStandaloneTray
        x: 15; y: 14; width: 241; height: 137; radius: 6
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.darker(transport.plastic, 1.65) }
            GradientStop { position: 1; color: transport.plastic }
        }
        border.color: transport.edge
        border.width: 1
    }
    // Two close-fitting side guides; the front case bevel remains clear.
    Repeater {
        model: transport.showsStandaloneTray ? [11, 255] : [11, 245]
        delegate: Rectangle {
            required property int modelData
            x: modelData; y: 45; width: 4; height: 59; radius: 1
            color: transport.edge
            border.color: transport.highlight
            border.width: 0.6
        }
    }
    Repeater {
        model: transport.reelCenters
        delegate: Item {
            required property int modelData
            objectName: "mediaCassetteDriveSpindle"
            width: 38; height: 38
            x: modelData - width / 2; y: transport.reelY - height / 2
            Rectangle {
                anchors.fill: parent; radius: width / 2
                color: transport.recess; border.color: transport.edge; border.width: 1.2
            }
            Rectangle {
                anchors.centerIn: parent; width: 28; height: 28; radius: width / 2
                color: "#44414B"; border.color: "#797683"; border.width: 1
            }
            Rectangle {
                anchors.centerIn: parent; width: 18; height: 18; radius: width / 2
                gradient: Gradient {
                    GradientStop { position: 0; color: "#DBD8E0" }
                    GradientStop { position: 0.45; color: "#9A97A2" }
                    GradientStop { position: 1; color: "#55525F" }
                }
                border.color: "#29262F"; border.width: 1
            }
            Repeater {
                model: 6
                delegate: Rectangle {
                    required property int index
                    x: 17; y: 7; width: 4; height: 8; radius: 1
                    color: "#C7C3CF"; border.color: "#676470"; border.width: 0.7
                    transform: Rotation {
                        origin.x: 2; origin.y: 12
                        angle: index * 60
                    }
                }
            }
            Rectangle {
                anchors.centerIn: parent; width: 7; height: 7; radius: width / 2
                color: "#37343D"; border.color: "#A5A1AF"; border.width: 0.7
            }
        }
    }
    // The locating posts mate with the two lower holes in the cassette.
    Repeater {
        model: transport.showLocatingPosts ? transport.locatingCenters : []
        delegate: Rectangle {
            required property int modelData
            objectName: "mediaCassetteLocatingPost"
            x: modelData - 4; y: transport.locatingY - 4
            width: 8; height: 8; radius: 4
            gradient: Gradient {
                GradientStop { position: 0; color: "#DDD9E3" }
                GradientStop { position: 1; color: "#66636F" }
            }
            border.color: "#3B3841"; border.width: 0.8
        }
    }
    // Tape head and capstan/pinch roller are recessed at the front edge.
    Item {
        objectName: "mediaCassetteHeadCarriage"
        x: 111; y: transport.engaged ? 138 : 148
        width: 37; height: 13
        Behavior on y { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
        Rectangle {
            anchors.fill: parent; radius: 2
            color: "#53515C"; border.color: "#92909B"; border.width: 1
        }
        Rectangle {
            x: 11; y: 0; width: 15; height: 7; radius: 1
            color: "#C2BECA"; border.color: "#777482"; border.width: 0.7
        }
    }
    Rectangle {
        x: 158; y: 146; width: 5; height: 11; radius: 2
        color: "#C5C1CD"; border.color: "#6D6976"; border.width: 0.6
    }
    Rectangle {
        x: transport.engaged ? 165 : 173; y: 144
        width: 10; height: 13; radius: 4
        color: "#17151B"; border.color: "#66636F"; border.width: 0.8
        Behavior on x { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
    }
    // Decorative exposed tray fasteners; the integrated Hi-Fi lid keeps
    // a clean perimeter. Real locating posts and hinge hardware stay put.
    Repeater {
        model: transport.showsStandaloneTray ? [{x:5,y:15},{x:270,y:15},{x:5,y:150},{x:270,y:150}] : []
        delegate: Rectangle {
            required property var modelData
            x: modelData.x; y: modelData.y; width: 5; height: 5; radius: 3
            color: "#393641"; border.color: "#9B97A5"; border.width: 0.6
            Rectangle { anchors.centerIn: parent; width: 3; height: 0.7; color: "#B3AFBB"; rotation: 35 }
        }
    }
}
