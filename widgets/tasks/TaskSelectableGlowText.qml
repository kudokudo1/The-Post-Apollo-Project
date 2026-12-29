import QtQuick
import "../../components"

// Audited ordinary text layout slot; legacy controls retain TaskGlowText.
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
    property bool surfaceSelectable: true
    property string surfaceRole: "ordinary"
    property var selectedTextDraftHandoff: null
    readonly property var surfaceEditor: glyph.surfaceEditor
    implicitWidth: glyph.implicitWidth
    implicitHeight: glyph.implicitHeight
    SelectableGohuText {
        id: glyph
        anchors.fill: parent
        // Legacy TaskGlowText uses AutoText. Plain strings without any tag
        // delimiter keep the same appearance and can be selected. Potential
        // markup retains legacy AutoText rendering with no selection layer;
        // we never expose markup as though it were the visible text.
        textFormat: glyph.text.indexOf("<") >= 0 ? Text.AutoText : Text.PlainText
        surfaceSelectable: root.surfaceSelectable
        surfaceRole: root.surfaceRole
        selectedTextDraftHandoff: root.selectedTextDraftHandoff
    }
    TextHashGlow {
        safeSource: root.visible && root.width > 0 && root.height > 0
                    && root.width <= 1024 && root.height <= 512
                    && glyph.text.length > 0 ? glyph : null
        foregroundColor: glyph.color
        requestedVisible: root.visible
    }
}
