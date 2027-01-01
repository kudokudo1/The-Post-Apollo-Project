import QtQuick
import QtQuick.Controls as Controls
import "OpenPresentationPolicy.js" as OpenPresentation

// Standard ActionButton interaction with an Open-specific passive artwork.
// Preserve the caller's caption and action semantics. Rectangular controls
// use the horizontal key; square controls use the diagonal icon alone.
ActionButton {
    id: button
    label: "OPEN"
    accentColor: Colors.orange
    Accessible.name: label.length ? label : "Open"
    Controls.ToolTip.visible: hovered && visible
    Controls.ToolTip.text: label.length ? label : "Open"
    Controls.ToolTip.delay: 500
    property bool compactIconOnly: false
    readonly property bool captionFits: horizontalArtwork && !compactIconOnly
        && label.length > 0 && OpenPresentation.captionFits(innerWidth,desiredHeight,labelItem.implicitWidth)
    showLabel: captionFits
    readonly property bool captioned: showLabel && captionFits
    readonly property real artworkGap: captioned ? 2 : 0
    readonly property real innerWidth: Math.max(0, width-2)
    readonly property real desiredHeight: Math.max(0, Math.min(height-4,28))
    // The physical shape decides orientation even when the caption must be
    // hidden. Reserve the full label only when there is room for both.
    readonly property real artworkBudget: captioned
        ? Math.max(Math.min(10,innerWidth*.28),innerWidth-artworkGap-Math.ceil(button.labelItem.implicitWidth))
        : innerWidth
    readonly property real horizontalRatio: OpenPresentation.horizontalRatio
    readonly property bool horizontalArtwork: OpenPresentation.horizontal(width,height)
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
