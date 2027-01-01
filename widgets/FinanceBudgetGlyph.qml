import QtQuick
import "../components"

// Exact Budget rail icon geometry; used once visibly and once as a hidden
// ink-only mask for a source-local blur. No button/finance state or actions.
Item {
    id: subIcon
    required property var modelData
    required property color ink
    GohuText {
        anchors.centerIn: parent
        visible: !subIcon.modelData.core
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        text: subIcon.modelData.icon
        textFormat: Text.PlainText
        font.pixelSize: 22
        fontSizeMode: Text.Fit
        minimumPixelSize: 12
        color: subIcon.ink
    }
    Row {
        id: subGlyphParts
        anchors.centerIn: parent
        visible: !!subIcon.modelData.core
        spacing: 0
        scale: Math.min(1, subIcon.width / Math.max(1, implicitWidth))
        GohuText {
            anchors.verticalCenter: parent.verticalCenter
            text: subIcon.modelData.prefix || ""
            font.pixelSize: 12
            color: subIcon.ink
        }
        GohuText {
            visible: !!subIcon.modelData.dollar
            anchors.verticalCenter: parent.verticalCenter
            text: subIcon.modelData.dollar || ""
            font.pixelSize: 24
            color: subIcon.ink
        }
        GohuText {
            text: subIcon.modelData.core || ""
            font.pixelSize: 31
            color: subIcon.ink
        }
        GohuText {
            anchors.verticalCenter: parent.verticalCenter
            text: subIcon.modelData.suffix || ""
            font.pixelSize: 12
            color: subIcon.ink
        }
    }
}
