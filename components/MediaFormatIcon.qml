import QtQuick
import "MediaFormatArtwork.js" as Formats

// The same editable carrier art can be used for a shelf icon or a physical drag.
Image {
    id: art
    property string fileName: ""
    property string format: Formats.formatFor(fileName)
    property bool detailed: false
    readonly property string artworkName: Formats.artworkName(format)
    readonly property string spindleKind: Formats.spindleKind(format)
    source: artworkName ? Qt.resolvedUrl(detailed
        ? "../assets/media/" + artworkName + ".svg"
        : "../assets/icons/" + artworkName + "-mini.svg") : ""
    fillMode: Image.PreserveAspectFit
    smooth: true
    sourceSize: Qt.size(detailed ? 480 : 64, detailed ? 480 : 64)
    Accessible.role: Accessible.Graphic
    Accessible.name: format.toUpperCase() + " media"
}
