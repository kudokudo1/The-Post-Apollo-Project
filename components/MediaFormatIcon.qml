import QtQuick
import "MediaFormatArtwork.js" as Formats

// The same editable carrier art can be used for a shelf icon or a physical drag.
Image {
    id: art
    property string fileName: ""
    property string format: Formats.formatFor(fileName)
    property bool detailed: false
    property double fileSizeBytes: -1
    readonly property string artworkName: Formats.artworkName(format)
    readonly property string spindleKind: Formats.spindleKind(format)
    source: artworkName ? Qt.resolvedUrl(detailed
        ? "../assets/media/" + artworkName + ".svg"
        : "../assets/icons/" + artworkName + "-mini.svg") : ""
    fillMode: Image.PreserveAspectFit
    smooth: true
    sourceSize: Qt.size(detailed ? 480 : 64, detailed ? 480 : 64)
    // Position follows the painted SVG rather than the surrounding Item.
    Text {
        readonly property string sizeInk: Formats.fileSizeLabel(art.fileSizeBytes)
        visible: art.detailed && art.format === "mp3" && art.status === Image.Ready
            && art.paintedWidth >= 100 && sizeInk.length > 0
        x: (art.width - art.paintedWidth) / 2 + art.paintedWidth * (96.5 / 121) - width / 2
        y: (art.height - art.paintedHeight) / 2 + art.paintedHeight * (63 / 121) - height / 2
        text: sizeInk
        textFormat: Text.PlainText
        color: "#fff0c7"
        font.pixelSize: Math.max(1, Math.round(art.paintedWidth * (4.5 / 121)))
    }
    Accessible.role: Accessible.Graphic
    Accessible.name: format.toUpperCase() + " media"
}
