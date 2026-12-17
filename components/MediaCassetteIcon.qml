import QtQuick

// Presentation only. Callers choose the approved palette and drag/mini size.
Image {
    id: cassette
    property string cassettePalette: "apollo" // "apollo" | "retro-apollo"
    property bool detailed: false
    readonly property string paletteName: cassettePalette === "retro-apollo" ? "retro-apollo" : "apollo"
    implicitWidth: detailed ? 280 : 32
    implicitHeight: detailed ? 165 : 32
    fillMode: Image.PreserveAspectFit
    sourceSize: detailed ? Qt.size(560,330) : Qt.size(64,64)
    source: Qt.resolvedUrl(detailed
        ? "../assets/media/mp3-" + paletteName + "-cassette.svg"
        : "../assets/icons/mp3-" + paletteName + "-mini.svg")
    Accessible.name: "MP3 cassette"
}
