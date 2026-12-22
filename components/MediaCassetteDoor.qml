import QtQuick
import QtQuick.Shapes

// A transparent lid on a fixed upper hinge. The X-axis rotation raises
// the front edge while leaving the two hinge barrels on the chassis.
Item {
    id: door
    property real angle: 0
    property bool fittedToCassette: false
    property bool flatPane: false
    property real flatPaneWidth: 244
    property bool squarePane: false
    property bool panePresentingScreen: false
    // Local projection of the fixed surround's clearance around the
    // nominal footprint. Extend the moving face, not the fixed divider.
    property real squareCoverSeal: 0
    // Positive extends the right lip of Tape A; negative extends the
    // left lip of Tape B. Never move either hinge or tape mechanism.
    property real joinedExtension: 0
    readonly property bool steppedCover: flatPane && (squarePane || Math.abs(joinedExtension) > 0)
    readonly property real capLeft: steppedCover ? Math.min(0,joinedExtension) + 0.2 : 0
    readonly property real capRight: steppedCover ? face.width + Math.max(0,joinedExtension) - 0.2 : face.width
    readonly property rect capFootprint: Qt.rect(capLeft, 2, capRight-capLeft, Math.max(0,face.height-8))
    readonly property rect paintedCap: squarePane
        ? Qt.rect(capFootprint.x - squareCoverSeal, capFootprint.y - squareCoverSeal,
            capFootprint.width + 2 * squareCoverSeal, capFootprint.height + 2 * squareCoverSeal)
        : capFootprint
    readonly property real joinLeft: joinedExtension < 0 ? 1.3 : 10
    readonly property real joinRight: joinedExtension > 0 ? 1.3 : 10
    readonly property rect baseInsert: Qt.rect(11, 9,
        Math.max(0,face.width-22), Math.max(0,face.height-25))
    // Display-safe coordinates on the actual moving pane, not a second
    // panel. The hinge and lower grip are outside this usable rectangle.
    readonly property rect smokedInsert: steppedCover
        ? Qt.rect(capLeft + joinLeft, 8, Math.max(0, capRight-capLeft-joinLeft-joinRight),
            Math.max(0, face.height - 24)) : baseInsert
    readonly property real apertureLeft: joinedExtension < 0 ? .55 : 1.4
    readonly property real apertureRight: joinedExtension > 0 ? .55 : 1.4
    readonly property rect originalPaneAperture: Qt.rect(smokedInsert.x + apertureLeft, smokedInsert.y + 1.4,
        Math.max(0, smokedInsert.width - apertureLeft - apertureRight), Math.max(0, smokedInsert.height - 2.8))
    readonly property rect paneAperture: squarePane ? smokedInsert : originalPaneAperture
    readonly property color matte: Qt.rgba(plastic.r, plastic.g, plastic.b, 1)

    function chamfer(x, y, w, h, r) {
        const right = x + w, bottom = y + h;
        return "M " + (x+r) + " " + y + " L " + (right-r) + " " + y
            + " L " + right + " " + (y+r) + " L " + right + " " + (bottom-r)
            + " L " + (right-r) + " " + bottom + " L " + (x+r) + " " + bottom
            + " L " + x + " " + (bottom-r) + " L " + x + " " + (y+r) + " Z ";
    }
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

        // One structural carrier with a real cut-out; the front only has
        // one moving plane. Matte plastic and smoked glass share its hinge.
        Shape {
            objectName: "mediaCassetteMatteCarrier"
            visible: door.flatPane
            anchors.fill: parent
            ShapePath {
                fillRule: ShapePath.OddEvenFill
                fillGradient: LinearGradient {
                    x1: 0; y1: 0; x2: 0; y2: face.height
                    GradientStop { position: 0; color: Qt.lighter(door.matte, 1.20) }
                    GradientStop { position: 0.23; color: door.matte }
                    GradientStop { position: 1; color: Qt.darker(door.matte, 1.17) }
                }
                strokeWidth: 0.9
                strokeColor: Qt.darker(door.matte, 1.52)
                PathSvg {
                    path: door.chamfer(0, 0, face.width, face.height, door.squarePane ? 0 : 4)
                        + door.chamfer(door.baseInsert.x, door.baseInsert.y,
                            door.baseInsert.width, door.baseInsert.height, door.squarePane ? 0 : 3)
                }
            }
        }
        // Raised molded overlay fastened to the moving carrier, not a
        // widened base or a fixed filler in the central tape well.
        Shape {
            objectName: "mediaCassetteRaisedScreenCover"
            visible: door.steppedCover
            anchors.fill: parent
            ShapePath {
                fillRule: ShapePath.OddEvenFill
                fillGradient: LinearGradient {
                    x1: 0; y1: 2; x2: 0; y2: face.height - 5
                    GradientStop { position: 0; color: Qt.lighter(door.matte, 1.53) }
                    GradientStop { position: 0.07; color: Qt.lighter(door.matte, 1.26) }
                    GradientStop { position: 0.60; color: Qt.lighter(door.matte, 1.10) }
                    GradientStop { position: 1; color: Qt.darker(door.matte, 1.22) }
                }
                // The fixed surround already draws the contact seam; a
                // second border here would recreate a dark stripe.
                strokeWidth: door.squarePane ? -1 : 1
                strokeColor: Qt.darker(door.matte, 1.70)
                PathSvg {
                    path: door.chamfer(door.paintedCap.x, door.paintedCap.y, door.paintedCap.width,
                        door.paintedCap.height, door.squarePane ? 0 : 2.4)
                        + door.chamfer(door.smokedInsert.x, door.smokedInsert.y,
                            door.smokedInsert.width,door.smokedInsert.height, door.squarePane ? 0 : 1.8)
                }
            }
        }
        Rectangle {
            id: glass
            objectName: "mediaCassetteSmokedInsert"
            visible: door.flatPane
            x: door.smokedInsert.x; y: door.smokedInsert.y
            width: door.smokedInsert.width; height: door.smokedInsert.height
            radius: door.squarePane ? 0 : 3
            border.width: 0.85
            border.color: door.squarePane ? "#BC10141A" : "#8820252C"
            gradient: door.squarePane ? squareSmoke : originalSmoke
            Gradient {
                id: originalSmoke
                GradientStop { position: 0; color: "#A12F3744" }
                GradientStop { position: 0.23; color: "#AB242A35" }
                GradientStop { position: 1; color: "#B51D222C" }
            }
            Gradient {
                id: squareSmoke
                GradientStop { position: 0; color: door.panePresentingScreen ? "#D3222B39" : "#82222B39" }
                GradientStop { position: 0.23; color: door.panePresentingScreen ? "#B018212C" : "#5118212C" }
                // Clearer horizontal view of the actual cassette and reels.
                GradientStop { position: 0.53; color: door.panePresentingScreen ? "#68111720" : "#28111720" }
                GradientStop { position: 0.79; color: door.panePresentingScreen ? "#9510161F" : "#4210161F" }
                GradientStop { position: 1; color: door.panePresentingScreen ? "#D9111620" : "#95111620" }
            }
            Rectangle {
                x: 3; y: 1.25; width: Math.max(0, parent.width - 6)
                height: 0.8; color: door.squarePane ? "#788997A5" : "#506D7B8B"
            }
        }
        Rectangle {
            objectName: "mediaCassetteCoverPane"
            visible: door.fittedToCassette && !door.flatPane
            anchors.fill: parent
            radius: 4
            gradient: Gradient {
                GradientStop { position: 0; color: "#C5293038" }
                GradientStop { position: 1; color: "#D423282E" }
            }
            border.color: "#1A1D23"
            border.width: 2
            Rectangle {
                anchors.fill: parent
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
            x: (parent.width - width) / 2; y: parent.height - height - (door.flatPane ? 3.5 : 0)
            width: door.flatPane ? 62 : 48; height: door.flatPane ? 6 : 7; radius: door.flatPane ? 0.8 : 2
            color: door.flatPane ? Qt.darker(door.matte, 1.32) : door.fittedToCassette ? "#303137" : door.plastic
            border.color: door.flatPane ? Qt.lighter(door.matte, 1.26) : door.fittedToCassette ? "#54545D" : door.highlight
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
            objectName: door.squarePane ? "mediaCassetteInteriorHingeSupport" : ""
            // The wide doors cover the fixed hinge shoulder on their outer
            // face. Show it only from the inside once the lid tips back.
            visible: !door.squarePane || door.angle >= 90
            z: door.squarePane ? -1 : 0
            x: modelData; y: door.hingeY + (door.squarePane ? 1 : -4)
            width: 25; height: 8; radius: 3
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
