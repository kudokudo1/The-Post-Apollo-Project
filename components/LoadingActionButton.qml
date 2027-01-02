import QtQuick
import QtQuick.Controls as Controls

// Authored loading control presentation. Existing ActionButton owns all
// pointer/keyboard/availability semantics; only the caller can report work
// and its outcome. This is not a replacement for arbitrary Refresh/Reset.
ActionButton {
    id: button
    property string loadingPhase: "idle"
    property real loadingProgress: -1
    property bool reducedMotion: false
    property bool compactIconOnly: false
    showLabel: false
    Accessible.name: label
    Controls.ToolTip.visible: hovered && visible && available
    Controls.ToolTip.text: button.Accessible.name
    Controls.ToolTip.delay: 500
    readonly property real artworkSize: Math.max(0, Math.min(width-4,height-4,24))
    readonly property bool captioned: !compactIconOnly && width > height*1.2
        && label.length > 0 && width >= artworkSize + caption.implicitWidth + 8
    readonly property real combinedWidth: artworkSize + (captioned ? caption.implicitWidth+3 : 0)
    LoadingOuroboros {
        id: artwork
        objectName: "loadingOuroborosArtwork"
        x: (parent.width-button.combinedWidth)/2
        anchors.verticalCenter: parent.verticalCenter
        width: button.artworkSize
        height: width
        ink: button.foregroundColor
        failureInk: button.pressed || button.hovered || button.effectiveSelected
            ? button.foregroundColor : Colors.red
        phase: button.loadingPhase
        progress: button.loadingProgress
        reducedMotion: button.reducedMotion
    }
    GohuText {
        id: caption
        objectName: "loadingRenderedCaption"
        visible: button.captioned
        x: artwork.x+artwork.width+3
        anchors.verticalCenter: parent.verticalCenter
        text: button.label
        font.pixelSize: button.labelPixelSize
        color: button.foregroundColor
        documentSelectionRole: "control"
    }
}
