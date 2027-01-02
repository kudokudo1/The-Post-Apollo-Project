import QtQuick
import QtQuick.Window
import "../../components" as Shared

// Exercise the real reusable button and its inherited ActionButton pointer
// engine. Do not instantiate TimeSettings, a shell window, or a host process.
Window {
    id: harness
    width: 290
    height: 150
    visible: true
    color: "#121212"

    property int reloadRequests: 0
    property int restartRequests: 0
    readonly property color expectedYellow: Shared.Colors.yellow
    readonly property color expectedOrange: Shared.Colors.orange
    readonly property color expectedMagenta: Shared.Colors.magenta
    readonly property color expectedBlack: Shared.Colors.black

    Shared.ReloadButton {
        id: button
        objectName: "universalReloadButton"
        x: 34
        y: 35
        onReloadRequested: harness.reloadRequests += 1
    }

    // Same dimensions and caption placement used by AppControl's actual
    // Restart App row, with an inert request counter instead of a host action.
    Shared.ReloadButton {
        id: wideRestart
        rerunArtworkEnabled: false
        objectName: "wideRestartApp"
        x: 20; y: 92
        width: 250; height: 34
        labelCenterOffsetX: 25 - width / 2
        onReloadRequested: harness.restartRequests += 1
        Shared.GohuText {
            anchors.left: parent.left
            anchors.leftMargin: 50
            anchors.verticalCenter: parent.verticalCenter
            text: "RESTART APP"
            color: wideRestart.foregroundColor
        }
    }

    function sampledGlow(button) {
        // Find the actual glow plane, not the position of a sibling. Molded
        // key and interior glow children can change the component's order.
        for (const child of button.contentItem.parent.children) {
            if (child.objectName === "buttonSampledArtworkGlow")
                return child;
        }
        return null;
    }

    readonly property var glyph: button.contentGlowSource
    readonly property var glow: sampledGlow(button)
    readonly property bool sourceAligned:
        !!glow && glow.trackedCustomOrigin!==null && glow.sourceAttached
        && Math.abs(glow.x - glyph.mapToItem(button.contentItem.parent,0,0).x) < 0.1
        && Math.abs(glow.y - glyph.mapToItem(button.contentItem.parent,0,0).y) < 0.1
        && Math.abs(glow.width - glyph.width) < 0.1
        && Math.abs(glow.height - glyph.height) < 0.1
}
