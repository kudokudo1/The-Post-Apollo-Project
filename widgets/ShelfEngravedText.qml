import QtQuick
import "../components"

// Shelf's original two-lip engraving, with a small lit ink face in the cut.
// Clip the short halo to the label slot, not the plastic around the slot.
Item {
    id: engraving
    property string text: ""
    property color ink: Colors.white
    property color recess: "#0B0610"
    property color highlight: "#907B9D"
    property int pixelSize: 10
    property int alignment: Text.AlignLeft
    readonly property bool whiteInk: Qt.colorEqual(ink, Colors.white)
    readonly property color glowInk: whiteInk ? Colors.cyan : ink

    implicitWidth: face.implicitWidth
    implicitHeight: Math.max(15, face.implicitHeight)
    clip: true

    GohuText {
        anchors.fill: parent
        anchors.topMargin: 1
        text: engraving.text
        textFormat: Text.PlainText
        color: engraving.highlight
        opacity: 0.90
        font.pixelSize: engraving.pixelSize
        horizontalAlignment: engraving.alignment
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
    GohuText {
        anchors.fill: parent
        text: engraving.text
        textFormat: Text.PlainText
        color: engraving.recess
        // Keep a dark groove visible above the illuminated floor.
        anchors.bottomMargin: 2
        font.pixelSize: engraving.pixelSize
        font.bold: true
        horizontalAlignment: engraving.alignment
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
    TextHashGlow {
        z: 1
        safeSource: engraving.visible && face.text.length > 0 && engraving.width > 0 ? face : null
        requestedVisible: engraving.visible
        foregroundColor: engraving.ink
        preferredGlowColor: engraving.glowInk
        // Keep the shared Post Apollo hash radius and taps; only dim the ink.
        opacity: 0.24
    }
    GohuText {
        id: face
        z: 2
        anchors.fill: parent
        text: engraving.text
        textFormat: Text.PlainText
        color: engraving.ink
        // Colored ink is light inside the cut, not a fresh opaque print.
        opacity: engraving.whiteInk ? 1.0 : 0.48
        font.pixelSize: engraving.pixelSize
        horizontalAlignment: engraving.alignment
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
}
