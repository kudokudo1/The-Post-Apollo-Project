import QtQuick

// Reusable Search control. The host owns the action and its availability.
ActionButton {
    id: root
    implicitWidth: 46
    implicitHeight: 44
    width: implicitWidth
    height: implicitHeight
    showLabel: false
    acceptedButtons: Qt.LeftButton
    keyboardActivationSignal: "leftClicked"

    Accessible.role: Accessible.Button
    Accessible.name: "Search"
    Accessible.onPressAction: {
        if (root.enabled && root.available && root.interactive)
            root.leftClicked(null)
    }

    accentColor: Colors.cyan
    // Keep the multicolor SVG legible in every button state.
    hoverFillColor: Colors.dark
    pressedFillColor: Colors.dark
    selectedFillColor: Colors.dark
    keyboardSelectedFillColor: Colors.dark
    contentGlowEnabled: false

    signal searchRequested()
    onLeftClicked: searchRequested()

    Image {
        anchors.centerIn: parent
        width: Math.max(0, Math.min(root.artworkFaceWidth - 8, 36))
        height: Math.max(0, Math.min(root.artworkFaceHeight - 6, 36))
        source: "../assets/icons/search-telescope.svg"
        sourceSize.width: 128
        sourceSize.height: 128
        fillMode: Image.PreserveAspectFit
        smooth: true
    }
}
