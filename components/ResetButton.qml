import QtQuick
import QtQuick.Controls as Controls

// Reset/Retry only. Do not substitute for navigation, undo/redo or refresh.
// The caller keeps its original command and availability; no operation is
// performed here. Compact callers intentionally render only the Ouroboros.
ActionButton {
    id:button
    label:"RESET"
    property bool compactIconOnly:false
    showLabel:false
    Accessible.name:label
    Controls.ToolTip.visible:hovered&&visible
    Controls.ToolTip.text:label
    Controls.ToolTip.delay:500
    contentGlowSource:null
    ResetActionContent {
        anchors.fill:parent
        caption:button.label
        captionPixelSize:button.labelPixelSize
        compactIconOnly:button.compactIconOnly
        ink:button.foregroundColor
        glowEnabled:button.available&&button.contentGlowEnabled&&!button.pressed
    }
}
