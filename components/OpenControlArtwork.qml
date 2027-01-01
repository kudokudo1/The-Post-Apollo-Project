import QtQuick

// One vector + the canonical sampled marker-only RGB halo. It is deliberately passive:
// the actual Open action still owns every pointer and keyboard event.
Item {
    id: control
    objectName: "openControlArtwork"
    property bool horizontal: false
    property bool rightFacing: false
    property bool illuminate: true
    property bool artworkHovered: false
    property bool artworkPressed: false
    property bool artworkSelected: false
    readonly property string inkState: artworkPressed ? "held" : artworkSelected ? "selected" : artworkHovered ? "hover" : ""
    OpenArtwork {
        id: artwork
        anchors.fill: parent
        horizontal: control.horizontal
        rightFacing: control.rightFacing
        inkState: control.inkState
    }
    Image {
        id: markers
        objectName: "openKeyMarkerMask"
        anchors.fill: artwork
        visible: false
        source: Qt.resolvedUrl("../assets/icons/open-key-" + artwork.artworkVariant + "-markers.svg")
        fillMode: Image.PreserveAspectFit
        asynchronous: false
        smooth: true
        sourceSize: artwork.sourceSize
    }
    SafeGaussianBlur {
        objectName: "openControlHash"
        anchors.fill: artwork
        safeSource: markers
        requestedVisible: control.visible && control.illuminate
        radius: VisualLanguage.textHashRadius
        samples: VisualLanguage.textHashSamples
        opacity: VisualLanguage.textHashOpacity
        transparentBorder: true
        z: -1
    }
}
