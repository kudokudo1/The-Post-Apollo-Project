import QtQuick

// A visual transport key only. Its caller owns action and capture custody.
DeckButton {
    id: key
    property string symbol: "play"
    property color symbolInk: symbol === "play" ? Colors.green : Colors.white

    artwork: MediaTransportGlyph {
        anchors.fill: parent
        symbol: key.symbol
        ink: key.symbolInk
    }
}
