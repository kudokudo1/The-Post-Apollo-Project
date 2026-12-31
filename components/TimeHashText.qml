import QtQuick
import Qt5Compat.GraphicalEffects
import "TimePunctuation.js" as TimePunctuation

// TimeW opts in; the effect is a sibling of the glyph inside the same
// layout item, so it never adds a positioner child or samples itself.
Item {
    id: root
    property bool glowActive: false
    property color punctuationGlowColor:"transparent"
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
    readonly property alias face: glyph
    readonly property alias contentWidth: glyph.contentWidth
    readonly property alias contentHeight: glyph.contentHeight
    implicitWidth: glyph.implicitWidth
    implicitHeight: glyph.implicitHeight
    baselineOffset: glyph.baselineOffset

    GohuText {
        id: glyph
        documentSelectionRole:root.textFormat===Text.RichText||root.textFormat===Text.MarkdownText?"exclude":"auto"
        documentSelectionValue:root.text
        anchors.fill: parent
        textFormat: root.textFormat === Text.RichText || root.textFormat === Text.MarkdownText
            ? root.textFormat : Text.StyledText
        text: root.textFormat === Text.MarkdownText ? root.text
            : root.textFormat === Text.StyledText || root.textFormat === Text.RichText
              ? TimePunctuation.styled(root.text) : TimePunctuation.plain(root.text)
    }

    // The foreground remains the only visible glyph. Build a matching
    // color mask only while the owner and this label are visible.
    readonly property bool glowReady: glowActive && visible && glyph.text.length > 0
        && glyph.width > 0 && glyph.height > 0
    readonly property var glowLayout: glowReady && root.textFormat !== Text.MarkdownText
        && (TimePunctuation.hasColorRuns(root.text)||punctuationGlowColor.a>0)
        ? TimePunctuation.glowInk(glyph.text, glyph.color, {
              [String(Colors.white)]: String(Colors.cyan),
              [String(Colors.yellow)]: String(Colors.orange),
              [String(Colors.green)]: String(Colors.omnitrix)
          }, punctuationGlowColor.a>0?String(punctuationGlowColor):null) : null

    Loader {
        active: root.glowReady && (!root.glowLayout || !root.glowLayout.mixed)
        sourceComponent: TextHashGlow {
            parent: root
            safeSource: glyph
            foregroundColor: root.glowLayout ? root.glowLayout.solid : glyph.color
            preferredGlowColor: root.glowLayout ? root.glowLayout.solid
                : foregroundColor === Colors.white ? Colors.cyan
                : foregroundColor === Colors.yellow ? Colors.orange
                : foregroundColor === Colors.green ? Colors.omnitrix : foregroundColor
        }
    }

    Loader {
        anchors.fill: parent
        z: -1
        active: root.glowReady && !!root.glowLayout && root.glowLayout.mixed
        sourceComponent: TextHashInkMask {
            glyph: root.face
            markup: root.glowLayout ? root.glowLayout.markup : ""
            ink: root.face.color
        }
    }
}
