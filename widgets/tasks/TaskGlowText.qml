import QtQuick
import "../../components"

// A layout slot with separate glyph and optical effect. The effect never
// participates in the surrounding Row/Column or changes its hit geometry.
Item {
    id: root
    property alias text: glyph.text
    property alias color: glyph.color
    property alias font: glyph.font
    property alias elide: glyph.elide
    property alias wrapMode: glyph.wrapMode
    property alias textFormat: glyph.textFormat
    property alias horizontalAlignment: glyph.horizontalAlignment
    property alias verticalAlignment: glyph.verticalAlignment
    implicitWidth: glyph.implicitWidth
    implicitHeight: glyph.implicitHeight
    GohuText {
        id: glyph
        anchors.fill: parent
    }
    TextHashGlow {
        safeSource: root.visible && root.width > 0 && root.height > 0
                    && root.width <= 1024 && root.height <= 512
                    && glyph.text.length > 0 ? glyph : null
        foregroundColor: glyph.color
        requestedVisible: root.visible
    }
}
