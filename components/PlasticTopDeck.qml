import QtQuick

// Opaque molded housing, using the existing DeckButton material recipe.
// Presentation only: callers retain the actual header, controls and screen.
// Geometry is supplied in this item's parent coordinate system.
Rectangle {
    id: deck
    property color plastic: "#19171F"
    property color plasticEdge: "#3D3746"
    property color plasticHighlight: "#5E5867"
    property color recessShadow: "#070609"
    property real railX: 0
    property real railY: 0
    property real railWidth: 0
    property real railHeight: 0
    property int recessInset: 3
    color: plastic
    border.color: plasticEdge
    border.width: 1
    radius: 0
    clip: true

    PlasticGrain {
        anchors.fill: parent
        anchors.margins: 2
        strength: 0.11
        density: 0.075
        mottleStrength: 0.040
    }
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 2
        height: 1
        color: deck.plasticHighlight
    }
    Rectangle {
        objectName: "plasticTopDeckRecess"
        x: deck.railX - deck.recessInset
        y: deck.railY - deck.recessInset
        width: Math.max(0, deck.railWidth + 2 * deck.recessInset)
        height: Math.max(0, deck.railHeight + 2 * deck.recessInset)
        visible: deck.railWidth > 0 && deck.railHeight > 0
        color: deck.recessShadow
        border.color: deck.plasticEdge
        border.width: 1
    }
    Rectangle {
        objectName: "plasticTopDeckScreenSeam"
        anchors.left: parent.left
        anchors.right: parent.right
        // A Rectangle's clip does not follow its rounded path. Keep the
        // lower inset seam inside the mold's actual painted corner.
        anchors.leftMargin: deck.radius
        anchors.rightMargin: deck.radius
        anchors.bottom: parent.bottom
        height: 2
        color: deck.recessShadow
    }
}
