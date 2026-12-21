import QtQuick
import "../components/MediaFormatArtwork.js" as MediaFormats

// Pure recorded-disc face. A transport owns the receipt and rotation;
// the artwork, raster and stamped line never depend on the current seat.
Item {
    id: face
    required property var disc
    property string pictureName: ""
    property string printName: ""
    readonly property int status: art.status

    Image {
        id: art
        objectName: face.pictureName
        anchors.fill: parent
        source: face.disc?.artwork ?? ""
        fillMode: Image.PreserveAspectFit
        sourceSize: Qt.size(480,480)
        smooth: true
        mipmap: true
    }
    Text {
        objectName: face.printName
        visible: (face.disc?.number ?? 0) > 0
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * (.5 + 25 / 81) - baselineOffset
        text: MediaFormats.takePrintLabel(face.disc?.number ?? 0)
        color: "#303d3d"
        font.family: "serif"
        font.italic: true
        font.pixelSize: Math.max(7,Math.round(parent.width*.089))
    }
}
