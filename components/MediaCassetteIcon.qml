import QtQuick

// Presentation only. Callers choose the approved palette and drag/mini size.
Item {
    id: cassette
    property string cassettePalette: "apollo" // "apollo" | "retro-apollo"
    property bool detailed: false
    property string printedName: ""
    property string printedKind: "FOLDER"
    readonly property string paletteName: cassettePalette === "retro-apollo" ? "retro-apollo" : "apollo"
    implicitWidth: detailed ? 280 : 32
    implicitHeight: detailed ? 165 : 32
    readonly property url source: artwork.source
    readonly property int status: artwork.status
    Accessible.name: "MP3 cassette"

    Image {
        id: artwork
        anchors.fill: parent
        fillMode: Image.PreserveAspectFit
        sourceSize: cassette.detailed ? Qt.size(560,330) : Qt.size(64,64)
        source: Qt.resolvedUrl(cassette.detailed
            ? "../assets/media/mp3-" + cassette.paletteName + "-cassette.svg"
            : "../assets/icons/mp3-" + cassette.paletteName + "-mini.svg")
    }
    // Existing title ruling on detailed MP3 cassette SVG (280 × 165).
    // Fit against the actual painted image, not a separate tile caption.
    Text {
        objectName:"cassetteGalleryFilenameInk"
        visible:cassette.detailed && cassette.printedName.length>0 && artwork.status===Image.Ready
        x:(cassette.width-artwork.paintedWidth)/2 + artwork.paintedWidth*47/280
        y:(cassette.height-artwork.paintedHeight)/2 + artwork.paintedHeight*88/165
        width:artwork.paintedWidth*166/280;height:artwork.paintedHeight*15/165
        text:cassette.printedName;textFormat:Text.PlainText;elide:Text.ElideMiddle
        font.pixelSize:Math.max(1,height*.9);font.bold:true;color:"#DCF3FA"
        horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter
    }
    Text {
        visible:cassette.detailed && cassette.printedName.length>0 && artwork.status===Image.Ready
        x:(cassette.width-artwork.paintedWidth)/2 + artwork.paintedWidth*47/280
        y:(cassette.height-artwork.paintedHeight)/2 + artwork.paintedHeight*103/165
        width:artwork.paintedWidth*166/280;height:artwork.paintedHeight*14/165
        text:cassette.printedKind;textFormat:Text.PlainText;elide:Text.ElideRight
        font.pixelSize:Math.max(1,height*.85);color:"#DCF3FA"
        horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter
    }
}
