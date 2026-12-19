import QtQuick

// The exposed male 3.5 mm tip. It travels with the plug or mic, never with the case.
Item {
    id: pin
    width: 7
    height: 14

    Rectangle {
        objectName: "mediaDeckJackContactMetal"
        anchors.fill: parent
        radius: 2
        antialiasing: true
        border.width: 0.65
        border.color: "#514658"
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "#716978" }
            GradientStop { position: 0.29; color: "#c9c0cd" }
            GradientStop { position: 0.52; color: "#eee6ec" }
            GradientStop { position: 0.77; color: "#aba0b1" }
            GradientStop { position: 1; color: "#655b6d" }
        }
    }
    Repeater {
        model: [0.34, 0.55]
        Rectangle {
            required property real modelData
            objectName: "mediaDeckJackInsulatorBand_" + index
            required property int index
            x: 0.5
            y: Math.round(pin.height * modelData)
            width: pin.width - 1
            height: 1.35
            radius: 0.45
            color: "#271c2f"
        }
    }
}
