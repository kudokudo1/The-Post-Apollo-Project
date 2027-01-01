import QtQuick

// Standard ActionButton interaction with an Open-specific passive artwork.
// Preserve the caller's caption and action semantics. Wide controls choose
// the long key only when its slot actually fits beside the existing label.
ActionButton {
    id: button
    label: "OPEN"
    accentColor: Colors.orange
    Accessible.name: label.length ? label : "Open"
    readonly property bool captioned: showLabel && label.length > 0
    readonly property real artworkGap: captioned ? 2 : 0
    readonly property real innerWidth: Math.max(0, width-2)
    readonly property real desiredHeight: Math.max(0, Math.min(height-4,28))
    // Reserve the genuine label extent where possible. In a tight button
    // retain a small diagonal icon and let the existing text elision rule
    // handle only the remaining caption extent.
    readonly property real artworkBudget: captioned
        ? Math.max(Math.min(10,innerWidth*.28),innerWidth-artworkGap-Math.ceil(button.labelItem.implicitWidth))
        : innerWidth
    readonly property real horizontalRatio: 134.1/54.0
    readonly property bool horizontalArtwork: artworkBudget >= horizontalRatio*Math.min(desiredHeight,16)
    readonly property real artworkHeight: horizontalArtwork
        ? Math.min(desiredHeight,artworkBudget/horizontalRatio) : Math.min(desiredHeight,artworkBudget)
    readonly property real artworkWidth: artworkHeight*(horizontalArtwork ? horizontalRatio : 1)
    readonly property real captionExtent: captioned
        ? Math.min(Math.ceil(button.labelItem.implicitWidth),Math.max(0,innerWidth-artworkWidth-artworkGap)) : 0
    readonly property real combinedExtent: artworkWidth + artworkGap + captionExtent
    contentPadding: Math.max(0,Math.floor(width-captionExtent))
    labelCenterOffsetX: captioned ? (artworkWidth+artworkGap)/2 : 0
    contentGlowEnabled: captioned
    OpenControlArtwork {
        width: button.artworkWidth
        height: button.artworkHeight
        x: (parent.width-button.combinedExtent)/2
        anchors.verticalCenter: parent.verticalCenter
        horizontal: button.horizontalArtwork
        // Preserve state fill/rim/label and disabled opacity from the
        // canonical ActionButton. Do not add RGB wash on bright state faces.
        illuminate: button.available && !button.hovered && !button.pressed && !button.selected
    }
}
