import QtQuick
import "TimePunctuation.js" as TimePunctuation

// TimeW opts in; the effect is a sibling of the glyph inside the same
// layout item, so it never adds a positioner child or samples itself.
Item {
    id: root
    property bool glowActive: false
    property string text: ""
    property int textFormat: Text.AutoText
    property alias color: glyph.color
    property alias font: glyph.font
    property alias fontSizeMode: glyph.fontSizeMode
    property alias minimumPixelSize: glyph.minimumPixelSize
    property alias elide: glyph.elide
    property alias wrapMode: glyph.wrapMode
    property alias horizontalAlignment: glyph.horizontalAlignment
    property alias verticalAlignment: glyph.verticalAlignment
    readonly property alias contentWidth: glyph.contentWidth
    readonly property alias contentHeight: glyph.contentHeight
    implicitWidth: glyph.implicitWidth
    implicitHeight: glyph.implicitHeight
    baselineOffset: glyph.baselineOffset

    GohuText {
        id: glyph
        anchors.fill: parent
        textFormat: root.textFormat === Text.RichText || root.textFormat === Text.MarkdownText
            ? root.textFormat : Text.StyledText
        text: root.textFormat === Text.MarkdownText ? root.text
            : root.textFormat === Text.StyledText || root.textFormat === Text.RichText
              ? TimePunctuation.styled(root.text) : TimePunctuation.plain(root.text)
    }

    Loader {
        active: root.glowActive && root.visible && glyph.text.length > 0
                && glyph.width > 0 && glyph.height > 0
        sourceComponent: TextHashGlow {
            parent: root
            safeSource: glyph
            foregroundColor: glyph.color
        }
    }
}
