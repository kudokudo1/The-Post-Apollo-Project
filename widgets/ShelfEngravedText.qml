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
    readonly property color glowInk: Qt.colorEqual(ink, Colors.white) ? Colors.cyan : ink

    implicitWidth: face.implicitWidth
    implicitHeight: Math.max(15, face.implicitHeight)
    clip: true

    GohuText {
        anchors.fill: parent
        anchors.topMargin: 1
        text: engraving.text
        textFormat: Text.PlainText
        color: engraving.highlight
        opacity: 0.70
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
        radius: 2
        samples: 5
        opacity: 0.66
    }
    GohuText {
        id: face
        z: 2
        anchors.fill: parent
        text: engraving.text
        textFormat: Text.PlainText
        color: engraving.ink
        font.pixelSize: engraving.pixelSize
        horizontalAlignment: engraving.alignment
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
}
