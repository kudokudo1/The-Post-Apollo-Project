import QtQuick

// Exact original Bluetooth dock engraving, independently colored core.
Text {
    property color coreInk: Colors.blue
    textFormat: Text.StyledText
    text: "(<font color='" + coreInk + "'>˓✟˒</font>)"
    color: Colors.white
    font.pixelSize: 20
}
