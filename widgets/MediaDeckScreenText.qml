import QtQuick
import "../components"

// Shared Hi-Fi screen ink: canonical hash glow with independent safe source.
Item {
    id: screenLabel

    property alias text: ink.text
    property alias color: ink.color
    property alias font: ink.font
    property alias textFormat: ink.textFormat
    property alias elide: ink.elide
    property alias wrapMode: ink.wrapMode
    property alias maximumLineCount: ink.maximumLineCount
    property alias horizontalAlignment: ink.horizontalAlignment
    readonly property int effectiveHorizontalAlignment: ink.effectiveHorizontalAlignment
    property alias verticalAlignment: ink.verticalAlignment
    property bool glowInViewport: true

    implicitWidth: ink.implicitWidth
    implicitHeight: ink.implicitHeight

    GohuText {
        id: ink
        anchors.fill: parent
    }

    Loader {
        anchors.fill: parent
        active: screenLabel.visible && screenLabel.glowInViewport && ink.text.length > 0
        sourceComponent: TextHashGlow {
            objectName: "mediaDeckScreenTextHashGlow"
            safeSource: ink
            foregroundColor: ink.color
        }
    }
}
