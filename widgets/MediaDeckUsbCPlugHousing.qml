import QtQuick
import "../components"

Item {
    id: art
    property real scaleFactor: width / 27
    property bool pressed: false
    property bool hovered: false
    property bool contacting: false
    readonly property real shoulder: height * .33
    readonly property real freeFace: height * .855
    readonly property real face: contacting ? height : freeFace

    // The silver shell is behind the molded overgrip, never a patch on its face.
    Rectangle {
        objectName: "usbCMetalNose"
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        width: art.width * .64
        height: art.height * .183
        radius: Math.min(height / 2, 2.9 * art.scaleFactor)
        visible: !art.contacting
        border.color: "#443B4A"
        gradient: Gradient {
            GradientStop { position: 0; color: "#77707E" }
            GradientStop { position: .40; color: "#E0D9E1" }
            GradientStop { position: .68; color: "#B4AEB8" }
            GradientStop { position: 1; color: "#65596C" }
        }
    }

    Rectangle {
        objectName: "usbCRubberRelief"
        anchors.horizontalCenter: parent.horizontalCenter
        width: art.width * .49
        height: art.shoulder + 3 * art.scaleFactor
        radius: 2.2 * art.scaleFactor
        border.color: "#16051F"
        gradient: Gradient {
            GradientStop { position: 0; color: "#16051F" }
            GradientStop { position: .42; color: "#30153E" }
            GradientStop { position: 1; color: "#472B56" }
        }
        Repeater {
            model: 4
            Item {
                required property int index
                x: parent.width * .13
                width: parent.width * .74
                height: 1.5 * art.scaleFactor
                y: parent.height * (.18 + index * .16)
                Rectangle { width: parent.width; height: parent.height * .58; color: "#16051F"; radius: height / 2 }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: parent.height * .42; color: "#6B5474"; opacity: .58; radius: height / 2 }
            }
        }
    }
    Rectangle {
        objectName: "usbCRubberGrip"
        y: art.shoulder
        width: art.width
        height: art.face - y
        radius: 2.8 * art.scaleFactor
        border.color: art.pressed ? Colors.magenta : art.hovered ? Colors.orange : "#16051F"
        gradient: Gradient {
            GradientStop { position: 0; color: "#16051F" }
            GradientStop { position: .28; color: "#30153E" }
            GradientStop { position: .77; color: "#472B56" }
            GradientStop { position: 1; color: "#16051F" }
        }
        Rectangle {
            x: parent.width * .13
            y: parent.height * .16
            width: Math.max(.55, art.scaleFactor * .7)
            height: parent.height * .61
            radius: width / 2
            color: "#79637F"
            opacity: .62
        }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * .86
            width: parent.width * .68
            height: Math.max(.55, art.scaleFactor * .7)
            radius: height / 2
            color: "#79637F"
            opacity: .62
        }
    }
    PlasticGrain {
        anchors.fill: parent
        strength: .11
        density: .075
        mottleStrength: .040
        clipPolygons: [
            [[width*.30, 2*art.scaleFactor], [width*.70, 2*art.scaleFactor],
             [width*.70, art.shoulder], [width*.30, art.shoulder]],
            [[width*.08, art.shoulder+2*art.scaleFactor], [width*.92, art.shoulder+2*art.scaleFactor],
             [width*.92, art.face-2*art.scaleFactor], [width*.08, art.face-2*art.scaleFactor]]
        ]
    }
}
