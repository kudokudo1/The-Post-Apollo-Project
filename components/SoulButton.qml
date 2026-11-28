import QtQuick

// Joy / Soul: contextual creator information. The owner retains popup state
// and click handlers. Use the ordinary ActionButton input and glow lifecycle.
ActionButton {
    id: root
    width: 28
    height: 28
    label: "i"
    showLabel: false
    contentPadding: 4
    accentColor: Colors.yellow
    idleForegroundColor: Colors.white
    hoverForegroundColor: Colors.orange
    selectedForegroundColor: Colors.magenta
    idleContentGlowColor: Colors.magenta
    hoverContentGlowColor: Colors.magenta
    pressedContentGlowColor: Colors.magenta
    selectedContentGlowColor: Colors.magenta
    keyboardSelectedContentGlowColor: Colors.magenta
    idleSoftGlowColor: Colors.magenta
    hoverSoftGlowColor: Colors.magenta
    pressedSoftGlowColor: Colors.magenta
    selectedSoftGlowColor: Colors.magenta
    keyboardSelectedSoftGlowColor: Colors.magenta
    // Compact artwork is ink only; the shared native sampled shadow supplies light.
    contentGlowRadius: 4
    contentGlowSamples: 5
    contentGlowIdleOpacity: VisualLanguage.actionContentIdleOpacity
    contentGlowSource: soulArtwork
    // Keep the normal ActionButton wash-safe perimeter and state fills.
    // Artwork has fixed semantic colors, including in selected state.
    acceptedButtons: Qt.LeftButton
    keyboardActivationSignal: "leftClicked"
    Accessible.name: "Information"

    Image {
        id: soulArtwork
        anchors.centerIn: parent
        width: Math.max(0, parent.width - root.contentPadding)
        height: Math.max(0, parent.height - root.contentPadding)
        source: Qt.resolvedUrl(root.pressed || root.selected || root.cursorPrimaryNotActivated
                               || (root.hovered && !root.pointerSecondaryHovered)
                               ? "../assets/prism/soul-joy-compact-active.svg"
                               : "../assets/prism/soul-joy-compact.svg")
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: false
        sourceSize.width: Math.max(1, Math.min(256, Math.ceil(width * 3)))
        sourceSize.height: Math.max(1, Math.min(256, Math.ceil(height * 3)))
    }
}
