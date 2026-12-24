import QtQuick

// Same retractable storage body for a loose observed device and a factory
// captive drive. Interaction and typed admission belong to their owner.
Item {
    id: drive
    property bool extended: false
    property bool contacting: false
    property bool held: false
    property bool hovered: false
    property real scaleFactor: 1
    property bool rearReceptacle: false
    readonly property var rearSocketItem: rearSocket
    width: 33*scaleFactor; height: 62*scaleFactor
    Item {
        width: 33; height: 62; transform: Scale { xScale: drive.scaleFactor; yScale: xScale }
        Rectangle {
            objectName: "portableStorageNose"
            width: 27 * .64; height: 62 * .183
            x: (parent.width-width)/2
            y: drive.extended ? parent.height-height : 34
            visible: !drive.contacting
            radius: Math.min(height/2,2.9); border.color: "#51475b"
            gradient: Gradient {
                GradientStop { position: 0; color: "#7e7384" }
                GradientStop { position: .52; color: "#e6e0ea" }
                GradientStop { position: 1; color: "#9f95a6" }
            }
            Behavior on y { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
        }
        Image { anchors.fill: parent; sourceSize: Qt.size(99,186); source: "../assets/icons/apollosong-captive-storage.svg" }
        MediaDeckUsbCSocket {
            id: rearSocket
            objectName: "portableStorageRearSocket"
            visible: drive.rearReceptacle
            width: 33; height: 8; fillMode: Image.PreserveAspectFit
            x: (parent.width-width)/2; y: -mouthEntry
        }
        Rectangle {
            objectName: "portableStorageSlider"
            x: 5; y: drive.extended ? 31 : 22; width: 23; height: 8; radius: 1.5
            color: drive.held ? "#a034a3" : drive.hovered ? "#765786" : "#4e3263"
            border.color: drive.held ? "#f977eb" : "#8c6d9b"
            Repeater {
                model: 3
                Rectangle { required property int index; x:8.5+index*3; y:1.6; width:.85; height:4.5; radius:.4; color:"#be9ccb" }
            }
            Behavior on y { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
        }
    }
}
