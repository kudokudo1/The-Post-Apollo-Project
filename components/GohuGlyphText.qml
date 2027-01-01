import QtQuick
import "GohuGlyphPolicy.js" as Glyphs

// Paint-only icon typography. The original Unicode sequence is never changed.
// Existing default-font and Noto renderers retain their actual fallback for
// unsupported characters, including ornaments, variation selectors and emoji.
Text {
    id: iconInk
    property string legacyGlyphFamily: Qt.application.font.family
    readonly property bool styledGlyphRun: textFormat===Text.StyledText||textFormat===Text.RichText
    readonly property bool gohuOwnsRun: Glyphs.supportsRun(text,styledGlyphRun)
    font.family: gohuOwnsRun ? Glyphs.preferredFamily : legacyGlyphFamily
}
