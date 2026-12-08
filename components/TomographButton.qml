import QtQuick
ActionButton {
    id: root
    objectName: "tomographButton"
    implicitWidth: 50
    implicitHeight: 50
    label: ""
    showLabel: false
    accentColor: Colors.cyan
    acceptedButtons: Qt.LeftButton
    keyboardActivationSignal: "leftClicked"
    Accessible.name: "Tomograph"
    contentGlowEnabled: false
    Image {
        anchors.centerIn: parent
        width: 44
        height: 44
        source: "../assets/tomograph/tomograph.svg"
        fillMode: Image.PreserveAspectFit
    }
}
