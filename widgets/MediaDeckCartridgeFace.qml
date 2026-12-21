import QtQuick

Item {
    id: face
    required property var cartridge
    // The original artwork conversation supplies the pack. Flip the static
    // gate only after its 0 0 425 335 shell is validated. Do not probe the disk.
    readonly property bool dataPlayArtworkReady: false
    readonly property bool dataPlay: cartridge?.kind === "dataplay-aac"
    Image {
        anchors.fill: parent
        visible: !!face.cartridge && (!face.dataPlay || face.dataPlayArtworkReady)
        source: !visible ? "" : Qt.resolvedUrl(face.dataPlay
            ? "../assets/media/aac-apollo-dataplay.svg" : "../assets/media/atrac1-apollo-minidisc.svg")
        fillMode: Image.Stretch
        sourceSize: face.dataPlay ? Qt.size(425,335) : Qt.size(230,220)
    }
    Rectangle {
        anchors.fill: parent
        visible: face.dataPlay && !face.dataPlayArtworkReady
        radius:3
        color:"#282832"
        border.color:"#a5a1a9"
        Text {
            anchors.centerIn:parent
            text:"DATAPLAY"
            color:"#d4d0db"
            font.pixelSize:Math.max(6,parent.width*.14)
        }
    }
}
