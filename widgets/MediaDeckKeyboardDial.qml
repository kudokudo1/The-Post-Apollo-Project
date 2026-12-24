import QtQuick
import "../components"

// PX-1 / PX-2 stepped selector cap, also used by PX-9 preview controls.
Item {
    id: dial
    required property color modeInk
    // Same stepped stack as the PX-6 selector at rest. The PX-1's
    // colored lid is continuous: no engraved rotary index or split.
    readonly property real rimDiameter: 58
    readonly property real centerDiameter: rimDiameter * 30/56
    Rectangle {
        anchors.centerIn: parent
        width: dial.rimDiameter; height: width; radius: width/2
        color: "#110918"; border.color: "#554d62"
    }
    Rectangle {
        objectName: "mediaDeckKeyboardDialFixedCollar"
        anchors.centerIn: parent
        width: dial.rimDiameter-4; height: width; radius: width/2
        border.color: "#938a9e"
        gradient: Gradient {
            GradientStop { position: 0; color: "#635b70" }
            GradientStop { position: .52; color: "#5e566a" }
            GradientStop { position: 1; color: "#554d62" }
        }
    }
    Rectangle {
        objectName: "mediaDeckKeyboardDialPedestal"
        anchors.centerIn: parent
        width: dial.centerDiameter+2.5; height: width; radius: width/2
        border.width: .65; border.color: "#5f4b63"
        gradient: Gradient {
            GradientStop { position: 0; color: "#89758b" }
            GradientStop { position: .37; color: "#453449" }
            GradientStop { position: 1; color: "#201623" }
        }
    }
    Item {
        anchors.centerIn: parent
        width: dial.centerDiameter; height: width
        Rectangle {
            objectName: "mediaDeckKeyboardDialCapWall"
            x: (parent.width-width)/2; y: 1.25
            width: parent.width-1.6; height: width; radius: width/2
            border.width: .65; border.color: "#392b3d"
            gradient: Gradient {
                GradientStop { position: 0; color: "#65556a" }
                GradientStop { position: .68; color: "#53435a" }
                GradientStop { position: 1; color: "#28202f" }
            }
        }
        Rectangle {
            objectName: "mediaDeckKeyboardDialProudCap"
            x: (parent.width-width)/2; y: (parent.height-height)/2-1.8
            width: parent.width-1.6; height: width; radius: width/2
            color: Qt.tint("#9c8da5",Qt.alpha(dial.modeInk,.57))
            border.width: .55; border.color: Qt.tint("#9d879f",Qt.alpha(dial.modeInk,.26))
            PlasticGrain {
                objectName: "mediaDeckKeyboardMoldedGrain"
                anchors.fill: parent; anchors.margins: .5; circularClip: true
                strength: .10; density: .075; mottleStrength: .02
            }
        }
    }
}
