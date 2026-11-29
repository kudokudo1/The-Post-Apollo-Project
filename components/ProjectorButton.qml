import QtQuick

// Reusable Projector control. The caller owns the formatting policy and state;
// this button never starts a classifier, rewrites text or changes a palette.
ActionButton {
    id: root
    objectName: "projectorButton"
    implicitWidth: 44
    implicitHeight: 44
    width: implicitWidth
    height: implicitHeight
    label: ""
    showLabel: false
    accentColor: Colors.cyan
    acceptedButtons: Qt.LeftButton
    keyboardActivationSignal: "leftClicked"
    Accessible.name: "Projector"
    Accessible.description: "Control semantic presentation in this context"
    contentGlowEnabled: false
    contentGlowSource: null
    property real beamGlowRadius: 3
    property bool beamGlowEnabled: true

    ProjectorArtwork {
        anchors.centerIn: parent
        width: Math.max(0, Math.min(root.width, root.height))
        height: width
        beamGlowEnabled: root.beamGlowEnabled && root.available
        beamGlowRadius: root.beamGlowRadius
        beamGlowOpacity: root.effectiveContentGlowOpacity
    }
}
