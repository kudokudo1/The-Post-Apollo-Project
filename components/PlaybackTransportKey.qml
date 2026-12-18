import QtQuick
import QtQuick.Shapes
import QtQuick.Effects

// Visual switch only. Mini Forest and Hi-Fi keep their own action custody.
DeckButton {
    id: key
    property string symbol: "play"
    property color symbolInk: symbol === "play" ? Colors.green : Colors.white
    property var compactMaterial: null
    property bool deeperCompactGlyph: false
    property string compactSeekBadge: ""
    // Hi-Fi-only illuminated keys. Other compact users retain their paint.
    property bool compactStateSpill: false
    readonly property bool hollowUnavailable: compactStateSpill && !available
    readonly property bool compactSpillActive: compactStateSpill && available && (hovered || pressed)
    readonly property bool compactTransport: compactMaterial !== null
    readonly property color compactInk: !available || pressed ? Colors.black
        : hovered ? Colors.orange : Colors.white
    readonly property color compactRim: pressed ? Colors.magenta
        : hovered ? (compactStateSpill ? Colors.yellow : Colors.cyan)
        : compactTransport ? compactMaterial.edge : "transparent"

    artwork: Loader {
        anchors.fill: parent
        active: !key.compactTransport
        sourceComponent: MediaTransportGlyph {
            symbol: key.symbol
            ink: key.symbolInk
        }
    }

    alternateFace: compactTransport ? compactHousing : null

    // A short straight 45-degree cut on the physical surface. The
    // inherited rectangular input region and travel are unchanged.
    component HardKeySurface: Item {
        id: hardFace
        property color color: "transparent"
        property real chamfer: 2
        property color edgeInk: "transparent"
        property real edgeWidth: 0
        Shape {
            anchors.fill: parent
            ShapePath {
                id: contour
                startX: r
                startY: e
                strokeColor: hardFace.edgeInk
                strokeWidth: hardFace.edgeWidth > 0 ? hardFace.edgeWidth : -1
                fillColor: hardFace.color
                joinStyle: ShapePath.MiterJoin
                readonly property real e: hardFace.edgeWidth / 2
                readonly property real r: Math.min(hardFace.chamfer, hardFace.width / 2, hardFace.height / 2)
                readonly property real w: hardFace.width - e
                readonly property real h: hardFace.height - e
                PathPolyline {
                    path: [Qt.point(contour.r, contour.e), Qt.point(contour.w-contour.r, contour.e),
                           Qt.point(contour.w, contour.r), Qt.point(contour.w, contour.h-contour.r),
                           Qt.point(contour.w-contour.r, contour.h), Qt.point(contour.r, contour.h),
                           Qt.point(contour.e, contour.h-contour.r), Qt.point(contour.e, contour.r),
                           Qt.point(contour.r, contour.e)]
                }
            }
        }
    }

    Component {
        id: compactHousing
        HardKeySurface {
            objectName: "mediaDeckTransportSocket"
            chamfer: 3
            color: key.hollowUnavailable ? Qt.darker(key.compactMaterial.recess, 2.6) : key.compactMaterial.recess
            edgeWidth: 1
            edgeInk: key.hollowUnavailable ? Qt.darker(key.compactMaterial.recess, 1.7) : key.compactMaterial.edge
            // Sample only a hard-cut outline behind the solid socket. The
            // glow can spill beyond it without washing the recessed plastic.
            Loader {
                objectName: "mediaDeckTransportRimSpill"
                anchors.fill: parent
                z: -1
                active: key.compactSpillActive && key.visible
                visible: active
                sourceComponent: HardKeySurface {
                    chamfer: 3
                    edgeInk: key.compactRim
                    edgeWidth: 1
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        shadowEnabled: true
                        blurMax: 12
                        shadowBlur: key.pressed ? 0.52 : 0.47
                        shadowColor: key.compactRim
                        shadowOpacity: key.pressed ? 0.57 : 0.52
                        shadowHorizontalOffset: 0
                        shadowVerticalOffset: 0
                    }
                }
            }
            Rectangle {
                objectName: "mediaDeckTransportSocketLip"
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom
                          leftMargin: 4; rightMargin: 4; bottomMargin: 1 }
                height: 1
                color: key.pressed || key.hovered ? key.compactRim : key.compactMaterial.highlight
                opacity: key.hollowUnavailable ? 0.28 : 0.58
            }
            HardKeySurface {
                objectName: "mediaDeckTransportInsetCap"
                x: key.hollowUnavailable ? 4 : 2
                y: key.hollowUnavailable ? 4 : key.pressed ? 3 : 2
                width: parent.width - 2 * x
                height: parent.height - (key.hollowUnavailable ? 8 : 4)
                chamfer: 2
                color: key.hollowUnavailable ? Colors.dark : key.compactMaterial.base
                edgeWidth: 1
                edgeInk: key.compactRim
                PlasticGrain {
                    anchors.fill: parent
                    anchors.margins: 2
                    visible: !key.hollowUnavailable
                    strength: key.compactMaterial.grain.strength
                    density: key.compactMaterial.grain.density
                    mottleStrength: key.compactMaterial.grain.mottle
                }
                Rectangle {
                    x: 4; y: 3; width: parent.width - 8; height: 1
                    color: key.pressed ? Colors.magenta : key.compactMaterial.highlight
                    opacity: key.hollowUnavailable ? 0.11 : key.pressed ? 0.30 : 0.60
                }
                Rectangle {
                    x: 4; y: parent.height - 5; width: parent.width - 8; height: 2
                    color: key.compactMaterial.recess
                }
                HardKeySurface {
                    anchors.fill: parent
                    chamfer: parent.chamfer
                    visible: key.pressed
                    color: Colors.black
                    opacity: 0.34
                }
                Item {
                    id: compactArtwork
                    anchors.fill: parent
                    MediaTransportGlyph {
                        objectName: "mediaDeckTransportGlyph"
                        anchors.centerIn: parent
                        anchors.horizontalCenterOffset: key.compactSeekBadge ? -5 : 0
                        width: 27; height: 23
                        symbol: key.symbol
                        ink: key.compactInk
                        engravedCut: Qt.darker(key.compactMaterial.recess, key.deeperCompactGlyph ? 1.60 : 1.30)
                        engravedDepth: key.deeperCompactGlyph ? 1.95 : 1.40
                        engravedLeftDepth: key.deeperCompactGlyph ? 0.90 : 0.55
                        engravedLip: Qt.alpha(key.compactMaterial.highlight, key.available ? 0.65 : 0.90)
                        stopColor: key.available ? Colors.red : key.compactMaterial.recess
                    }
                    GohuText {
                        objectName: "mediaDeckTransportSeekBadge"
                        anchors { horizontalCenter: parent.horizontalCenter; verticalCenter: parent.verticalCenter }
                        anchors.horizontalCenterOffset: 11
                        anchors.verticalCenterOffset: 3
                        text: key.compactSeekBadge
                        visible: text.length > 0
                        textFormat: Text.PlainText
                        font.pixelSize: 8
                        color: key.compactInk
                    }
                }
                SafeDropShadow {
                    objectName: "mediaDeckTransportArtworkHalo"
                    anchors.fill: compactArtwork
                    safeSource: compactArtwork
                    requestedVisible: key.pressed || key.hovered
                    color: key.pressed ? Colors.magenta
                        : key.compactStateSpill ? Colors.orange : Colors.yellow
                    radius: key.compactStateSpill ? (key.pressed ? 8 : 7) : 5
                    samples: key.compactStateSpill ? (key.pressed ? 17 : 15) : 11
                    opacity: key.compactStateSpill ? (key.pressed ? 0.70 : 0.64) : 0.65
                }
            }
        }
    }
}
