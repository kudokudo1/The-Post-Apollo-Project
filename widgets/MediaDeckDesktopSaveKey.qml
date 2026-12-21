import QtQuick

// Opt-in affordance inside the portable item's existing solid input mask.
// No new popup window, desktop hit region, or change to right-click actions.
Rectangle {
    id: key
    property bool pending: false
    signal requested()
    width: Math.min(parent.width*.72,117)
    height: 19
    radius: 4
    color: mouse.pressed ? "#292537" : mouse.containsMouse ? "#443965" : "#302843"
    border.color: mouse.containsMouse ? "#d0b1ff" : "#847199"
    border.width: 1
    Accessible.role: Accessible.Button
    Accessible.name: "Save to Desktop"
    Accessible.description: "Park this exact original media on the desktop"
    Accessible.onPressAction: if (visible && !pending) requested()
    Text {
        anchors.centerIn:parent
        text:key.pending ? "SAVING" : key.width >= 91 ? "SAVE TO DESKTOP" : "SAVE"
        textFormat:Text.PlainText
        color:"#f5edff"
        font.pixelSize:9
        font.bold:true
    }
    MouseArea {
        id: mouse
        anchors.fill:parent
        acceptedButtons:Qt.LeftButton
        enabled:!key.pending
        hoverEnabled:true
        onClicked:key.requested()
    }
}
