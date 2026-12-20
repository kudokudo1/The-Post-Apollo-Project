import QtQuick

// Exposed spindle presentation only. A caller supplies typed, square disc art;
// it owns pickup/drop and media state. No drive, transport or input area here.
Item {
    id: bay
    objectName: "mediaDeckOpticalSpindleBay"
    property color plastic: "#211B29"
    property color edge: "#584363"
    property color highlight: "#907B9D"
    property color recess: "#0B0610"
    property color ink: "#55CFCA"
    property string discKind: ""
    property Component discArtwork
    property real spindleAngle: 0
    readonly property real scalePerMillimetre: fullDiameter / 120
    readonly property real fullDiameter: Math.max(0, Math.floor(Math.min(
        2 * Math.min(spindleCenter.x - 7, width - spindleCenter.x - 7),
        2 * Math.min(spindleCenter.y - 7, height - spindleCenter.y - 7))))
    readonly property real miniDiameter: fullDiameter * (80 / 120)
    readonly property real centerHoleDiameter: fullDiameter * (15 / 120)
    readonly property point spindleCenter: Qt.point(width * .56, height * .45)
    readonly property rect seatedDiscRect: discRectFor(discKind)
    visible: fullDiameter >= 40
    clip: true

    function discRectFor(kind) {
        const size = kind === "mini-cd" ? miniDiameter
            : ["cd", "dvd", "blu-ray"].includes(kind) ? fullDiameter : 0;
        return Qt.rect(spindleCenter.x - size / 2, spindleCenter.y - size / 2, size, size);
    }

    Item {
        id: well
        width: bay.fullDiameter
        height: width
        x: bay.spindleCenter.x - width / 2
        y: bay.spindleCenter.y - height / 2

        // Shadow, lower shell and rolled metal lip. Leave the disc plane
        // open without drawing a cover, drawer, or generic disc artwork.
        Rectangle {
            anchors.centerIn: parent; anchors.verticalCenterOffset: 2
            width: parent.width + 6; height: width
            radius: width / 2
            color: Qt.alpha(bay.recess, .86)
        }
        Rectangle {
            objectName: "mediaDeckOpticalFullDiameterWell"
            anchors.centerIn: parent
            width: parent.width + 4; height: width
            radius: width / 2
            border.width: 1
            border.color: Qt.tint(bay.edge, Qt.alpha(bay.highlight,.22))
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.darker(bay.plastic,1.56) }
                GradientStop { position: .55; color: bay.recess }
                GradientStop { position: 1; color: Qt.tint(bay.plastic,Qt.alpha(bay.highlight,.18)) }
            }
        }
        Rectangle {
            anchors.centerIn: parent
            width: parent.width - 5; height: width
            radius: width / 2
            color: Qt.darker(bay.plastic,1.4)
            border.width: 1
            border.color: Qt.alpha(bay.recess,.88)
        }
        Rectangle {
            objectName: "mediaDeckOpticalMiniLandingEtch"
            anchors.centerIn: parent
            width: bay.miniDiameter; height: width
            radius: width / 2
            color: "transparent"
            border.width: 1
            border.color: Qt.alpha(bay.highlight,.28)
        }

        // BC–1's exposed opening approaches the hub from the left.
        // Our subdued guide and lens model are visual, not drive circuitry.
        Rectangle {
            objectName: "mediaDeckOpticalPickupAperture"
            x: parent.width * .05
            y: (parent.height - height) / 2
            width: parent.width * .45
            height: Math.max(8,parent.height * .14)
            radius: Math.min(3,height / 4)
            color: bay.recess
            border.width: 1
            border.color: Qt.alpha(bay.highlight,.29)
            Rectangle {
                x: parent.width * .11; y: parent.height * .23
                width: parent.width * .67; height: 1
                color: Qt.alpha(bay.highlight,.40)
            }
            Rectangle {
                x: parent.width * .11; y: parent.height * .73
                width: parent.width * .67; height: 1
                color: Qt.alpha(bay.highlight,.24)
            }
            Rectangle {
                x: parent.width * .46 - width / 2
                anchors.verticalCenter: parent.verticalCenter
                width: parent.height * .66; height: width
                radius: width / 2
                color: Qt.tint(bay.plastic,Qt.alpha(bay.ink,.25))
                border.width: 1
                border.color: bay.edge
            }
        }
        Rectangle {
            anchors.centerIn: parent
            width: bay.fullDiameter * (30 / 120); height: width
            radius: width / 2
            color: bay.recess
            border.width: 1
            border.color: bay.edge
        }
    }

    Loader {
        id: discPlane
        objectName: "mediaDeckOpticalArtworkPlane"
        active: bay.visible && !!bay.discArtwork && bay.seatedDiscRect.width > 0
        x: bay.seatedDiscRect.x; y: bay.seatedDiscRect.y
        width: bay.seatedDiscRect.width; height: bay.seatedDiscRect.height
        sourceComponent: bay.discArtwork
    }

    Rectangle {
        objectName: "mediaDeckOpticalCenterSpindle"
        rotation: bay.spindleAngle
        x: bay.spindleCenter.x - width / 2
        y: bay.spindleCenter.y - height / 2
        width: Math.max(0,bay.centerHoleDiameter * .94); height: width
        radius: width / 2
        border.width: 1
        border.color: "#625668"
        gradient: Gradient {
            GradientStop { position: 0; color: "#47434b" }
            GradientStop { position: .49; color: "#29262d" }
            GradientStop { position: 1; color: "#0c0a10" }
        }
        Repeater {
            model: 3
            delegate: Item {
                required property int index
                anchors.fill: parent
                rotation: 120 * index
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height * .12
                    width: Math.max(1,parent.width * .14)
                    height: Math.max(1,parent.height * .18)
                    radius: width / 3
                    color: "#77727c"
                }
            }
        }
        Rectangle {
            // Small recessed cap shows where the bare disc locates.
            anchors.centerIn: parent
            width: parent.width * .34; height: width
            radius: width / 2
            color: "#09080b"
        }
    }
}
