import QtQuick
import qs.components
import qs.components as Components

// The same archive action in Projects Board, Table and Roadmap.
// Archive is separate from red Remove. Preserve two-step arming in caller.
Item {
    id: root
    height: 26 // Table default; Board (20) and Roadmap (24) override.

    property bool enabledAction: true
    property bool armed: false
    signal triggered()

    Components.ActionButton {
        anchors.fill: parent
        available: root.enabledAction
        selected: root.armed
        label: root.armed ? "CONFIRM" : "ARCHIVE"
        // Retain blue/white archive identity while the changing text
        // and its sampled glow stay in the same local coordinate space.
        trackLabelGlowLocally: true
        labelPixelSize: 10
        labelMinimumPixelSize: 8
        contentPadding: 2

        // Persistent white lettering, including hover, press and confirmation.
        // Black fill preserves contrast; blue marks the archive action.
        accentColor: Colors.blue
        idleForegroundColor: Colors.white
        hoverForegroundColor: Colors.white
        pressedForegroundColor: Colors.white
        selectedForegroundColor: Colors.white
        keyboardSelectedForegroundColor: Colors.white

        idleFillColor: Colors.black
        hoverFillColor: Colors.black
        pressedFillColor: Colors.dark
        selectedFillColor: Colors.black
        keyboardSelectedFillColor: Colors.black

        idleBorderColor: Colors.blue
        hoverBorderColor: Colors.blue
        pressedBorderColor: Colors.blue
        selectedBorderColor: Colors.blue
        keyboardSelectedBorderColor: Colors.blue

        idleContentGlowColor: Colors.blue
        hoverContentGlowColor: Colors.blue
        pressedContentGlowColor: Colors.blue
        selectedContentGlowColor: Colors.blue
        idleSoftGlowColor: Colors.blue
        hoverSoftGlowColor: Colors.blue
        pressedSoftGlowColor: Colors.blue
        selectedSoftGlowColor: Colors.blue

        onTriggered: root.triggered()
    }
}
