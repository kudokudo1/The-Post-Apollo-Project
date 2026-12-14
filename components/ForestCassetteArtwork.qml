import QtQuick

// Presentation only. Rotation follows observed capture, not button presses.
Item {
    id: tape
    property bool captureActive: false
    property var plasticMaterial: Colors.forestPlastic("post-apollo-black")
    property color accent: Colors.cyan
    implicitWidth: 108
    implicitHeight: 32
    Rectangle {
        anchors.fill: parent
        color: tape.plasticMaterial.base
        border.color: tape.plasticMaterial.edge
        radius: 2
    }
    Rectangle {
        anchors.fill: parent
        anchors.margins: 3
        color: tape.plasticMaterial.recess
        border.color: tape.accent
        Rectangle {
            anchors.centerIn: parent
            width: parent.width * 0.65
            height: parent.height * 0.32
            color: Colors.magenta
            opacity: tape.captureActive ? 1 : 0.55
        }
        Repeater {
            model: [0.23, 0.77]
            delegate: Item {
                id: reel
                required property real modelData
                width: Math.min(parent.height - 4, parent.width * 0.30)
                height: width
                x: parent.width * modelData - width / 2
                anchors.verticalCenter: parent.verticalCenter
                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: tape.plasticMaterial.base
                    border.color: Colors.white
                }
                Item {
                    id: hub
                    anchors.fill: parent
                    Repeater {
                        model: 6
                        delegate: Item {
                            required property int index
                            anchors.fill: parent
                            rotation: index * 60
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: parent.height * 0.16
                                width: Math.max(1, parent.width * 0.10)
                                height: parent.height * 0.18
                                color: Colors.white
                            }
                        }
                    }
                    NumberAnimation on rotation {
                        from: 0; to: 360; duration: 1800
                        loops: Animation.Infinite
                        running: tape.visible && tape.captureActive
                    }
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: 3; height: 3; radius: 1.5
                    color: Colors.white
                }
            }
        }
    }
}
