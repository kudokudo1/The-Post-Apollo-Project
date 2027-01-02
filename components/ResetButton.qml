import QtQuick
import QtQuick.Controls as Controls

// Reset/Retry only. Do not substitute for navigation, undo/redo or refresh.
// The caller keeps its original command and availability; no operation is
// performed here. Compact callers intentionally render only the Ouroboros.
ActionButton {
    id:button
    label:"RESET"
    property bool compactIconOnly:false
    property bool resetArtworkEnabled:true
    showLabel:!resetArtworkEnabled && label.length>0
    Accessible.name:label
    Controls.ToolTip.visible:resetArtworkEnabled&&hovered&&visible
    Controls.ToolTip.text:button.Accessible.name
    Controls.ToolTip.delay:500
    contentGlowSource:resetArtworkEnabled?null:labelItem
    Loader {
        anchors.fill:parent
        active:button.resetArtworkEnabled
        sourceComponent:ResetActionContent {
            activationTarget: button
            activationMode: "action"
            caption:button.label
            repeatLifecycle:button.repeatLifecycle
            failureInk:button.hovered || button.pressed || button.effectiveSelected
                ? button.foregroundColor : Colors.red
            captionPixelSize:button.labelPixelSize
            compactIconOnly:button.compactIconOnly
            ink:button.foregroundColor
            glowEnabled:button.available&&button.enabled&&button.contentGlowEnabled&&!button.pressed
        }
    }
}
