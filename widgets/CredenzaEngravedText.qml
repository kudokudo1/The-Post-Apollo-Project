import QtQuick
import "../components"

// Credenza's original two-lip engraving, with a small lit ink face in the cut.
// Hardware keys clip to their label slot; continuous plastic lettering
// lets the stock outer halo fade into the surrounding material.
Item {
    id: engraving
    property string text: ""
    property color ink: Colors.white
    property color recess: "#0B0610"
    property color highlight: "#907B9D"
    property int pixelSize: 10
    property int alignment: Text.AlignLeft
    // Continuous plastic lettering shares a thicker, lit cut.
    property bool luminousCut: false
    property bool sharpDeepCut: false
    property bool strongStroke: luminousCut
    property real innerStrength: luminousCut ? 0.50 : 0.32
    property real outerStrength: luminousCut ? 0.56 : 0.24
    readonly property bool whiteInk: Qt.colorEqual(ink, Colors.white)
    // Reserve room for the standard halo at a left-aligned title slot edge.
    // Centered hardware keys already have side clearance.
    readonly property real haloInset: !luminousCut && alignment === Text.AlignLeft
        ? Math.min(VisualLanguage.textHashRadius, Math.floor(width / 14)) : 0
    readonly property color glowInk: whiteInk ? Colors.cyan : ink

    implicitWidth: face.implicitWidth
    implicitHeight: Math.max(15, face.implicitHeight)
    clip: !luminousCut

    GohuText {
        anchors.fill: parent
        anchors.leftMargin: engraving.haloInset
        anchors.rightMargin: engraving.haloInset
        anchors.topMargin: 1
        text: engraving.text
        textFormat: Text.PlainText
        color: engraving.highlight
        opacity: engraving.sharpDeepCut ? 0.62 : engraving.luminousCut ? 0.77 : 0.90
        font.bold: engraving.strongStroke
        font.pixelSize: engraving.pixelSize
        horizontalAlignment: engraving.alignment
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
    GohuText {
        anchors.fill: parent
        anchors.leftMargin: engraving.haloInset
        anchors.rightMargin: engraving.haloInset
        text: engraving.text
        textFormat: Text.PlainText
        objectName: "engravedTextUpperWall"
        color: engraving.sharpDeepCut ? Qt.darker(engraving.recess, 1.30) : engraving.recess
        // Keep a dark groove visible above the illuminated floor.
        anchors.bottomMargin: engraving.sharpDeepCut ? 4 : engraving.luminousCut ? 3 : 2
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
        opacity: engraving.outerStrength
    }
    GohuText {
        id: face
        z: 2
        anchors.fill: parent
        anchors.leftMargin: engraving.haloInset
        anchors.rightMargin: engraving.haloInset
        text: engraving.text
        textFormat: Text.PlainText
        color: engraving.ink
        // Colored ink is light inside the cut, not a fresh opaque print.
        opacity: engraving.whiteInk ? 1.0 : engraving.luminousCut ? 0.58 : 0.48
        font.bold: engraving.strongStroke
        font.pixelSize: engraving.pixelSize
        horizontalAlignment: engraving.alignment
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
    // Light the bottom of the cut using the same glyph mask, not a blue
    // rectangle or a second opaque face. The stock hash samples face alone.
    Item {
        anchors.left: parent.left
        anchors.right: parent.right
        y: Math.floor(engraving.height / 2 - (engraving.luminousCut ? face.contentHeight * 0.05 : 0))
        height: Math.ceil(face.contentHeight * (engraving.luminousCut ? 0.32 : 0.50))
        z: 3
        visible: !engraving.whiteInk && engraving.innerStrength > 0
        clip: true
        GohuText {
            x: face.x
            y: -parent.y
            width: face.width
            height: face.height
            text: face.text
            textFormat: face.textFormat
            color: engraving.ink
            opacity: engraving.innerStrength
            font.pixelSize: engraving.pixelSize
            font.bold: engraving.strongStroke
            horizontalAlignment: engraving.alignment
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
    }
}
