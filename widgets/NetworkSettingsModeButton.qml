import QtQuick
import QtQuick.Controls as Controls
import "../components"

// A Network settings action always fits its owner's available chassis.
// Keep full action identity and ordinary ModeButton interaction/glow; only
// the painted label adapts. At its readable minimum, elide rather than
// extending the content or hit face over neighbouring controls.
ModeButton {
    id: button
    textOnly: true
    property int preferredLabelFontSize: 11
    property int minimumLabelFontSize: 8
    property int labelSidePadding: 4
    labelMaximumWidth: Math.max(1,width-2*labelSidePadding)
    labelFontSize: Math.max(minimumLabelFontSize,Math.min(preferredLabelFontSize,
        Math.floor(preferredLabelFontSize*labelMaximumWidth/Math.max(1,labelMetrics.advanceWidth))))
    Accessible.name: labelText
    Controls.ToolTip.visible: hovered && documentLabelItem?.truncated === true
    Controls.ToolTip.delay: 500
    Controls.ToolTip.text: labelText

    TextMetrics {
        id: labelMetrics
        font.family: "GohuFont 11 Nerd Font Mono"
        font.pixelSize: button.preferredLabelFontSize
        text: button.labelText
    }
}
