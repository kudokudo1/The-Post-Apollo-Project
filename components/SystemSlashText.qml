import QtQuick
import Qt5Compat.GraphicalEffects
import "SystemHelpPolicy.js" as SystemHelp

// Occupies the same layout slot as GohuText. Never used for a text editor
// or a repeating process/device row.
GohuText {
    id: root
    property string plainValue: ""
    property bool useSlashInk: true
    property bool halo: true
    property color haloColor: color === Colors.white ? Colors.cyan
        : color === Colors.yellow ? Colors.orange
        : color === Colors.green ? Colors.omnitrix : color
    property real haloOpacity: VisualLanguage.textHashOpacity
    readonly property bool hasSlash: useSlashInk && plainValue.indexOf("/") >= 0

    textFormat: hasSlash ? Text.StyledText : Text.PlainText
    text: hasSlash ? SystemHelp.slashInk(plainValue) : plainValue
    layer.enabled: halo && visible && hasSlash && width > 0 && height > 0
    layer.samplerName: "source"
    layer.effect: DropShadow {
        horizontalOffset: 0
        verticalOffset: 0
        radius: VisualLanguage.textHashRadius
        samples: VisualLanguage.textHashSamples
        transparentBorder: true
        cached: false
        color: Qt.rgba(root.haloColor.r, root.haloColor.g, root.haloColor.b,
                       root.haloColor.a * root.haloOpacity)
    }
}