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
    // Optional fixed grain texture when only the bottom of the chassis moves.
    property real stableGrainHeight: 0
    property var sceneLight: null
    // Optional independent vertical rise for the upper 2 cuts, measured
    // from the top of the housing. Lower corners keep the normal 45° cut.
    property real straightTopCornerRise: straightCornerCut
    readonly property real topRise: cut > 0
        ? Math.max(1, Math.min(straightTopCornerRise, height / 2)) : 0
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
        property bool reflectScene: false
        readonly property var field: reflectScene ? deck.sceneLight : null
        readonly property real corner: Math.max(0, deck.cut - (2 - Math.SQRT2) * inset)
        // Parallel ledges: preserve the old rim's perpendicular spacing
        // when the upper x and y intercepts differ.
        readonly property real parallelInset: inset * (1 - 1 / Math.SQRT2)
        function intercept(run, rise) {
            if (rise <= 0) return 0;
            const slope = run / rise;
            return Math.max(inset, run + parallelInset * Math.sqrt(1 + slope * slope) - inset * slope);
        }
        readonly property real capX: intercept(deck.cut, deck.topRise)
        readonly property real capY: intercept(deck.topRise, deck.cut)
        anchors.fill: parent
        visible: deck.cut > 0
        LinearGradient {
            id: sceneSheen
            x1: outline.width * (0.5 + (outline.field?.x ?? 0) * 0.64)
            y1: outline.height * (0.5 + (outline.field?.y ?? 0) * 0.53)
            x2: outline.width - x1
            y2: outline.height - y1
            GradientStop { position: 0.00; color: outline.field ? Qt.tint(outline.ink, Qt.alpha(outline.field.ink, 0.17)) : outline.ink }
            GradientStop { position: 0.43; color: outline.field ? Qt.tint(outline.ink, Qt.alpha(outline.field.ink, 0.08)) : outline.ink }
            GradientStop { position: 0.66; color: Qt.darker(outline.ink, 1.11) }
            GradientStop { position: 0.82; color: Qt.darker(outline.ink, 1.32) }
            // A restrained bounce inside the shadow, not a second key light.
            GradientStop { position: 0.95; color: outline.field
                ? Qt.tint(Qt.darker(outline.ink, 1.20), Qt.alpha(outline.field.ink, 0.052)) : outline.ink }
            GradientStop { position: 1.00; color: Qt.darker(outline.ink, 1.17) }
        }
        ShapePath {
            fillColor: outline.ink
            fillGradient: outline.field ? sceneSheen : null
            strokeColor: outline.edge
            strokeWidth: outline.edgeWidth
            joinStyle: ShapePath.MiterJoin
            startX: outline.capX
            startY: outline.inset
            PathLine { x: outline.width - outline.capX; y: outline.inset }
            PathLine { x: outline.width - outline.inset; y: outline.capY }
            PathLine { x: outline.width - outline.inset; y: outline.height - outline.corner }
            PathLine { x: outline.width - outline.corner; y: outline.height - outline.inset }
            PathLine { x: outline.corner; y: outline.height - outline.inset }
            PathLine { x: outline.inset; y: outline.height - outline.corner }
            PathLine { x: outline.inset; y: outline.capY }
            PathLine { x: outline.capX; y: outline.inset }
        }
    }
    Loader {
        anchors.fill: parent
        active: deck.cut > 0
        sourceComponent: ChamferOutline {
            objectName: "plasticTopDeckSheenFace"
            ink: deck.plastic
            reflectScene: true
        }
    }
    component MoldedGrain: PlasticGrain {
        strength: 0.11
        density: 0.075
        mottleStrength: 0.040
    }
    Loader {
        anchors.fill: parent
        active: deck.stableGrainHeight <= 0
        sourceComponent: MoldedGrain {
            objectName: "plasticTopDeckResizableGrain"
            anchors.fill: parent
            anchors.margins: deck.cut > 0 ? 0 : 2
            straightCornerCut: deck.cut
            straightTopCornerRise: deck.topRise
        }
    }
    Loader {
        anchors.fill: parent
        active: deck.stableGrainHeight > 0
        sourceComponent: Item {
            // Only the clip changes size. Use a backing tall enough to paint
            // both end states once, with a tiny separate grain strip for the
            // moving bottom chamfers. No full-surface mask or shader is needed.
            Item {
                width: parent.width
                height: Math.max(0, parent.height - deck.cut)
                clip: true
                MoldedGrain {
                    objectName: "plasticTopDeckCachedGrain"
                    width: parent.width
                    height: deck.stableGrainHeight
                    straightCornerCut: deck.cut
                    straightTopCornerRise: deck.topRise
                }
            }
            MoldedGrain {
                objectName: "plasticTopDeckCachedGrainHeel"
                width: parent.width
                height: deck.cut
                y: parent.height - height
                visible: height > 0
                clipPolygons: [[[0, 0], [width, 0], [width - height, height], [height, height]]]
            }
        }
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
