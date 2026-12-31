import QtQuick
import QtQuick.Shapes

// Shared radio engraving: Hotspot retains the original cross; Bluetooth
// uses the actual recognizable rune, with exactly the same surrounding
// text shaping. Only the center picks up the contextual semantic ink.
Text {
    id: engraving
    property color coreInk: Colors.blue
    readonly property color innerWaveInk: Colors.white
    property bool hotspot: false
    textFormat: Text.StyledText
    text: "(<font color='" + innerWaveInk + "'>˓</font><font color='"
          + (hotspot ? coreInk : "#00000000") + "'>✟</font><font color='"
          + innerWaveInk + "'>˒</font>)"
    color: Colors.white
    font.pixelSize: 20

    // The transparent old center reserves the exact original single-line
    // advance. Paint the rune once, as a native vector with the same center.
    Shape {
        id: rune
        objectName: "networkBluetoothRune"
        visible: !engraving.hotspot
        anchors.centerIn: parent
        width: engraving.font.pixelSize * .45
        height: engraving.font.pixelSize * .73
        ShapePath {
            strokeColor: engraving.coreInk
            strokeWidth: Math.max(1, engraving.font.pixelSize * .075)
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            startX: rune.width * .5
            startY: rune.height * .06
            PathLine { x: rune.width * .5; y: rune.height * .94 }
            PathLine { x: rune.width * .91; y: rune.height * .72 }
            PathLine { x: rune.width * .09; y: rune.height * .28 }
            PathMove { x: rune.width * .09; y: rune.height * .72 }
            PathLine { x: rune.width * .91; y: rune.height * .28 }
            PathLine { x: rune.width * .5; y: rune.height * .06 }
        }
    }
}
