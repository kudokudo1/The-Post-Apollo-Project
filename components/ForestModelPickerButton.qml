import QtQuick

// Exact Forest flower and star control; the caller owns model selection.
DockButton {
    id: modelPickerButton
    height: 32
    width: 39
    radius: 0
    acceptedButtons: Qt.LeftButton
    Accessible.name: "Open Forest model selector"

    normalForegroundColor: Colors.green
    hoverForegroundColor: Colors.green
    pressedForegroundColor: Colors.green
    openForegroundColor: Colors.magenta

    normalDockGlowColor: Colors.green
    hoverDockGlowColor: Colors.green
    pressedDockGlowColor: Colors.green
    openGlowColor: Colors.magenta

    normalContentGlowColor: Colors.green
    hoverContentGlowColor: Colors.green
    pressedContentGlowColor: Colors.green
    contentGlowSource: pickerFlower
    trackArtworkGlowLocally: true
    trackNestedArtworkGlowLocally: true

    // Border follows the same resolved color as flower/glow.
    border.width: 1
    border.color: dockGlowColor

    // Forest dock precedent: white idle/hover ornaments,
    // magenta together with the flower when open.
    readonly property color pickerStarColor:
        modelPickerButton.open ? Colors.magenta : Colors.white

    Item {
        id: modelPickerArt
        anchors.centerIn: parent
        width: 34
        height: 30

        GohuText {
            id: pickerLeftStar
            anchors.left: parent.left
            anchors.top: parent.top
            text: "⊹"
            textFormat: Text.PlainText
            font.pixelSize: 14
            color: modelPickerButton.pickerStarColor
        }
        GohuText {
            id: pickerFlower
            anchors.centerIn: parent
            text: "❦︎๋࣭"
            textFormat: Text.PlainText
            font.pixelSize: 19
            color: modelPickerButton.foregroundColor
        }
        GohuText {
            id: pickerRightStars
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            text: "⭑"
            textFormat: Text.PlainText
            font.pixelSize: 13
            color: modelPickerButton.pickerStarColor
        }
    }
}
