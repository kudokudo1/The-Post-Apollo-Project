import QtQuick

Item {
    id: face
    required property var cartridge
    readonly property bool blankDataPlay: cartridge?.kind === "blank-dataplay"
    readonly property bool dataPlay: blankDataPlay || cartridge?.kind === "dataplay-aac"
    Image {
        anchors.fill: parent
        visible: !!face.cartridge && printed.status !== Image.Ready
        source: !face.cartridge ? "" : Qt.resolvedUrl(face.blankDataPlay ? "../assets/media/dataplay-blank.svg" : face.dataPlay
            ? "../assets/media/aac-apollo-dataplay-orange.svg" : "../assets/media/atrac1-apollo-minidisc.svg")
        fillMode: face.dataPlay ? Image.PreserveAspectFit : Image.Stretch
        sourceSize: face.dataPlay ? Qt.size(422,335) : Qt.size(230,220)
    }
    Image {
        id: printed
        anchors.fill: parent
        visible: face.dataPlay && status === Image.Ready
        source: face.dataPlay && !face.blankDataPlay ? face.cartridge.face ?? "" : ""
        fillMode: Image.PreserveAspectFit
        sourceSize: Qt.size(422,335)
    }
}
