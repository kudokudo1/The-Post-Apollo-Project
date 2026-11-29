import QtQuick
import Qt5Compat.GraphicalEffects

// P42 operator-selected geometry. Every SVG is an alpha plane, not a palette
// authority. Same viewBox and raster extent keep all planes co-registered.
Item {
    id: root
    objectName: "projectorArtwork"
    implicitWidth: 48
    implicitHeight: 48

    property color structureColor: Colors.white
    property color filmColor: Colors.magenta
    property color opticsColor: Colors.cyan
    property color emblemColor: Colors.orange
    property color cavityColor: Colors.black
    property bool beamGlowEnabled: true
    property real beamGlowRadius: 3
    property real beamGlowOpacity: 0.75

    readonly property real extent: Math.max(0, Math.min(width, height))
    readonly property int rasterExtent: Math.max(1, Math.min(256, Math.ceil(extent * 2)))
    // The order is intentional: lower tape above supports but below reels;
    // cyan lens under foreground white rim; opaque cavity only where required.
    readonly property var planes: [
        { name: "rear-tape", ink: filmColor },
        { name: "supports", ink: structureColor },
        { name: "lower-tape", ink: filmColor },
        { name: "occlusion", ink: cavityColor },
        { name: "reels", ink: filmColor },
        { name: "lens", ink: opticsColor },
        { name: "structure", ink: structureColor },
        { name: "emblem", ink: emblemColor },
        { name: "magenta-beam", ink: filmColor, beam: true },
        { name: "cyan-beam", ink: opticsColor, beam: true },
        { name: "orange-beam", ink: emblemColor, beam: true }
    ]

    Item {
        anchors.centerIn: parent
        width: root.extent
        height: width

        Repeater {
            model: root.planes
            delegate: Item {
                id: plane
                required property var modelData
                anchors.fill: parent
                readonly property bool isBeam: modelData.beam === true
                // Native beam-only glow, source-local, never a whole-icon halo.
                layer.enabled: isBeam && root.beamGlowEnabled && root.visible
                               && width > 0 && height > 0
                               && mask.status === Image.Ready
                               && root.beamGlowOpacity > 0 && root.beamGlowRadius > 0
                layer.samplerName: "source"
                layer.effect: DropShadow {
                    horizontalOffset: 0
                    verticalOffset: 0
                    radius: Math.max(0, Math.min(12, root.beamGlowRadius))
                    samples: 15
                    transparentBorder: true
                    cached: false
                    color: Qt.rgba(plane.modelData.ink.r, plane.modelData.ink.g,
                                   plane.modelData.ink.b, Math.max(0, Math.min(1, root.beamGlowOpacity)))
                }

                Image {
                    id: mask
                    anchors.fill: parent
                    source: Qt.resolvedUrl("../assets/prism/projector-p42-" + plane.modelData.name + ".svg")
                    sourceSize: Qt.size(root.rasterExtent, root.rasterExtent)
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    asynchronous: false
                    cache: true
                    // Qt supplies this layer's own alpha texture to the effect.
                    layer.enabled: root.visible && width > 0 && height > 0 && status === Image.Ready
                    layer.samplerName: "source"
                    layer.effect: ColorOverlay {
                        color: plane.modelData.ink
                        cached: false
                    }
                }
            }
        }
    }
}
