import QtQuick
import QtQuick.Shapes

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
    property real straightCornerCut: 0
    readonly property real cut: Math.max(0, Math.min(straightCornerCut, width / 2, height / 2))
    color: cut > 0 ? "transparent" : plastic
    border.color: plasticEdge
    border.width: cut > 0 ? 0 : 1
    radius: 0
    clip: true

    // Hardware chamfers are eight straight cuts, not a rounded rectangle
    // hidden under darker trim. No layer effect or full-frame mask is needed.
    component ChamferOutline: Shape {
        id: outline
        property real inset: 0
        property color ink: "transparent"
        property color edge: "transparent"
        property real edgeWidth: 0
        readonly property real corner: Math.max(0, deck.cut - (2 - Math.SQRT2) * inset)
        anchors.fill: parent
        visible: deck.cut > 0
        ShapePath {
            fillColor: outline.ink
            strokeColor: outline.edge
            strokeWidth: outline.edgeWidth
            joinStyle: ShapePath.MiterJoin
            startX: outline.corner
            startY: outline.inset
            PathLine { x: outline.width - outline.corner; y: outline.inset }
            PathLine { x: outline.width - outline.inset; y: outline.corner }
            PathLine { x: outline.width - outline.inset; y: outline.height - outline.corner }
            PathLine { x: outline.width - outline.corner; y: outline.height - outline.inset }
            PathLine { x: outline.corner; y: outline.height - outline.inset }
            PathLine { x: outline.inset; y: outline.height - outline.corner }
            PathLine { x: outline.inset; y: outline.corner }
            PathLine { x: outline.corner; y: outline.inset }
        }
    }
    Loader {
        anchors.fill: parent
        active: deck.cut > 0
        sourceComponent: ChamferOutline { ink: deck.plastic }
    }
    PlasticGrain {
        anchors.fill: parent
        anchors.margins: deck.cut > 0 ? 0 : 2
        straightCornerCut: deck.cut
        strength: 0.11
        density: 0.075
        mottleStrength: 0.040
    }
    Loader {
        anchors.fill: parent
        active: deck.cut > 0
        sourceComponent: Item {
            ChamferOutline {
                inset: 0.7
                edge: deck.plasticEdge
                edgeWidth: 1.4
            }
            ChamferOutline {
                objectName: "plasticTopDeckChamferLip"
                inset: 2.5
                edge: Qt.alpha(deck.plasticHighlight, 0.46)
                edgeWidth: 1
            }
        }
    }
    Rectangle {
        visible: deck.cut === 0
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
        anchors.leftMargin: deck.cut > 0 ? deck.cut : deck.radius
        anchors.rightMargin: deck.cut > 0 ? deck.cut : deck.radius
        anchors.bottom: parent.bottom
        height: 2
        color: deck.recessShadow
    }
}
