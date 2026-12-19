import QtQuick
import "../components"

Item {
    id: art
    property real scaleFactor: width / 27
    property bool pressed: false
    property bool hovered: false
    property bool contacting: false
    Rectangle {
        width: parent.width*.53; height: parent.height*.39
        anchors.horizontalCenter: parent.horizontalCenter
        y: 0; radius: 2
        color: "#382744"; border.color: "#716279"
        Repeater {
            model: 4
            Rectangle {
                required property int index
                x: 2; width: parent.width-4; height: 1
                y: 3+index*3*art.scaleFactor; color: "#21172b"
            }
        }
    }
    Rectangle {
        width: parent.width; height: parent.height*.64
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height*.30; radius: 2.8 * art.scaleFactor
        border.color: art.pressed ? Colors.magenta : art.hovered ? Colors.orange : "#746580"
        gradient: Gradient {
            GradientStop { position: 0; color: "#4d3957" }
            GradientStop { position: 1; color: "#201627" }
        }
    }
    Rectangle {
        width: parent.width*.61; height: parent.height*.11
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        visible: !art.contacting
        radius: height*.35
        color: "#b3a8ba"; border.color: "#625a6e"
    }
}
