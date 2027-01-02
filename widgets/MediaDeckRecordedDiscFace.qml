import QtQuick
import "../components/MediaFormatArtwork.js" as MediaFormats
import "../components"
import "MediaDeckWrittenCdrPolicy.js" as Written

// Pure recorded-disc face. A transport owns the receipt and rotation;
// the artwork, raster and stamped line never depend on the current seat.
Item {
    id: face
    required property var disc
    property string pictureName: ""
    property string printName: ""
    readonly property int status: art.status
    readonly property var written:Written.metadata(disc)
    property int artworkPixels:480

    Image {
        id: art
        objectName: face.pictureName
        anchors.fill: parent
        source: face.written ? Qt.resolvedUrl("../assets/media/data-cdr-written.svg") : face.disc?.artwork ?? ""
        fillMode: Image.PreserveAspectFit
        sourceSize: Qt.size(face.artworkPixels,face.artworkPixels)
        smooth: true
        mipmap: true
    }
    Loader {
        objectName:"mediaDeckWrittenCdrPrint"
        active:!!face.written && art.status===Image.Ready && art.paintedWidth>=55
        anchors.centerIn:art
        width:art.paintedWidth;height:art.paintedHeight
        sourceComponent:MediaFormatGalleryPrint {
            printWindows:face.written.windows
            fileName:face.written.name
            fileSizeBytes:face.written.bytes
        }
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
