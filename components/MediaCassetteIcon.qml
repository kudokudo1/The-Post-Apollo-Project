import QtQuick

// Presentation only. Callers choose the approved palette and drag/mini size.
Item {
    id: cassette
    property string cassettePalette: "apollo" // "apollo" | "retro-apollo"
    property bool detailed: false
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
}
