import QtQuick

// Actual monochrome Trash dock glyph. Use Qt Text's normal system fallback
// rather than Gohu text for the text-presentation recycle symbol.
Text {
    text: "♻︎"
    textFormat: Text.PlainText
}
