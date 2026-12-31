import QtQuick

// Presentation only: a stored-data deletion affordance, never a window
// close, popup dismissal, or direct writer. Caller retains its exact guard.
ActionButton {
    id: burn
    documentSelectionRole: "exclude"
    implicitWidth: 29
    implicitHeight: 27
    width: implicitWidth
    height: width * 16 / 17
    destructive: true
    accentColor: Colors.red
    acceptedButtons: Qt.LeftButton
    property bool useStandardActionFace: false
    redActionFace: !useStandardActionFace && !normalFace && Qt.colorEqual(accentColor, Colors.red)
    // Preserve caller-owned two-step confirmation text (e.g. TASKS YES).
    property string confirmationLabel: ""
    label: confirmationLabel
    showLabel: confirmationLabel.length > 0
    labelPixelSize: 10
    contentPadding: 2
    Accessible.name: showLabel ? "Confirm deletion" : "Delete stored item"

    // Confirmation text retains the ordinary ActionButton glow. The flame
    // instead uses the actual multicolor HASH mask, never the flat red tint.
    contentGlowSource: showLabel ? labelItem : null
    Item {
        id: burnArtworkHost
        objectName: "burnArtworkHost"
        anchors.centerIn: parent
        width: Math.max(1,Math.min(burn.width,burn.height)-4)
        height: width
        visible: !burn.showLabel
        ArtworkHashGlow {
            objectName: "burnArtworkHashGlow"
            anchors.fill: glyph
            z: -1
            safeSource: glyph
            requestedVisible: burn.visible && !burn.showLabel && burn.contentGlowEnabled
                && glyph.status === Image.Ready
            stateOpacity: burn.effectiveContentGlowOpacity
        }
        Image {
            id: glyph
            objectName: "burnGlyph"
            anchors.fill: parent
            source: "../assets/icons/burn.svg"
            sourceSize: Qt.size(Math.ceil(width),Math.ceil(height))
            fillMode: Image.PreserveAspectFit
            smooth: true
            mipmap: false
        }
    }
}
