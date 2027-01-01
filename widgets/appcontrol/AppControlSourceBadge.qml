import QtQuick
import "../../components"

// The source label is metadata from AppControl's actual launch/packaging
// policy, not from the application's name or sampled icon. Its crisp ink
// and its independent semantic hash never tint the title/artwork above it.
GohuText {
    id: badge
    objectName: "appControlAppSourceLabel"
    required property string sourceLabel
    property bool unavailable: false
    property bool idleGlowActive: true
    readonly property color sourceGlowColor: sourceLabel === "APOLLO" || sourceLabel === "FLATPAK"
        ? Colors.magenta : Colors.cyan
    readonly property color sourceInk: sourceLabel === "APOLLO" ? Colors.orange
        : sourceLabel === "FLATPAK" ? Colors.magenta : Colors.cyan
    text: sourceLabel
    font.pixelSize: 10
    elide: Text.ElideRight
    color: unavailable ? Colors.white : sourceInk
    opacity: unavailable ? 0.58 : 0.82

    Loader {
        anchors.fill: parent
        active: badge.visible
        z: -1
        sourceComponent: TextHashInkMask {
            objectName: "appControlAppSourceHash"
            glyph: badge
            markup: badge.text
            ink: badge.sourceGlowColor
            glowActive: badge.idleGlowActive
            // Preserve the small subtitle's restrained illumination while
            // using the canonical safe text mask, not sampled app-icon ink.
            opacity: 0.45
        }
    }
}
