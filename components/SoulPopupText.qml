import QtQuick
import Qt5Compat.GraphicalEffects

// Lock Help sampled text recipe. Shadow alpha does not dim the ink.
GohuText {
    id: root
    property bool glowEnabled: true
    property color glowColor: color
    font.pixelSize: 11
    textFormat: Text.PlainText
    layer.enabled: glowEnabled && visible && Window.window !== null && width > 0 && height > 0 && GraphicsInfo.api !== GraphicsInfo.Software
    layer.samplerName: "source"
    layer.effect: DropShadow {
        horizontalOffset: 0
        verticalOffset: 0
        radius: 6
        samples: 7
        color: Qt.rgba(root.glowColor.r, root.glowColor.g,
                       root.glowColor.b, root.glowColor.a * 0.60)
        transparentBorder: true
        cached: false
    }
}
