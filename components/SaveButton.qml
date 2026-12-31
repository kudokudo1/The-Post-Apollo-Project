import QtQuick
import QtQuick.Window

// Reusable Save control. The host owns the action and its availability.
ActionButton {
    id: root
    implicitWidth: 46
    implicitHeight: 44
    width: implicitWidth
    height: implicitHeight
    showLabel: false
    property real cardRotation:0
    acceptedButtons: Qt.LeftButton
    keyboardActivationSignal: "leftClicked"

    Accessible.role: Accessible.Button
    Accessible.name: "Save"
    Accessible.onPressAction: {
        if (root.enabled && root.available && root.interactive)
            root.leftClicked(null)
    }

    accentColor: Colors.blue
    // Keep the multicolor SVG legible in every button state.
    hoverFillColor: Colors.dark
    pressedFillColor: Colors.dark
    selectedFillColor: Colors.dark
    keyboardSelectedFillColor: Colors.dark
    contentGlowEnabled: false

    signal saveRequested()
    onLeftClicked: saveRequested()

    Image {
        anchors.centerIn: parent
        objectName: "saveButtonCardArtwork"
        rotation:root.cardRotation
        readonly property real fitWidth: Math.max(0, Math.min(root.artworkFaceWidth - 8, 36))
        readonly property real fitHeight: Math.max(0, Math.min(root.artworkFaceHeight - 6, 36))
        readonly property real cardAspect: 56 / 72
        readonly property real scaleFactor: Math.max(1, Screen.devicePixelRatio)
        readonly property int pixelWidth: Math.floor(Math.min(fitWidth, fitHeight * cardAspect) * scaleFactor + .000001)
        readonly property int pixelHeight: Math.floor(Math.min(fitHeight, fitWidth / cardAspect) * scaleFactor + .000001)
        width: pixelWidth / scaleFactor
        height: pixelHeight / scaleFactor
        visible: width > 0 && height > 0
        source: "../assets/icons/save-card.svg"
        // Rasterize the actual SVG at the device-pixel size of its fitted
        // face. Fixed 128px raster + bilinear downsample drops subpixel
        // silhouette strokes differently at each compact button width.
        sourceSize.width: Math.max(1, pixelWidth)
        sourceSize.height: Math.max(1, pixelHeight)
        fillMode: Image.PreserveAspectFit
        smooth: true
    }
}
