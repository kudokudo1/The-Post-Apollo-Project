import QtQuick
import Quickshell
import "modules"

ShellRoot {
    PanelWindow {
        id: panel
        anchors { top: true; left: true }
        implicitWidth: 340
        implicitHeight: 160
        color: "#121212"
        Bluetooth {
            id: glyph
            x: 78; y: 55
            width: implicitWidth
            height: implicitHeight
        }
        // Identical control and color, except no sampled content shadow.
        // It witnesses whether the cyan halo is actually painted.
        Bluetooth {
            x:178; y:55
            width:implicitWidth; height:implicitHeight
            interactive:false
            contentGlowEnabled:false
        }
        Timer {
            running:true; repeat:true; interval:100
            onTriggered: console.info("BLUETOOTH_GLYPH_STATE", JSON.stringify({
                core:glyph.glyphCoreColor.toString(), halo:glyph.contentGlowColor.toString(),
                foreground:glyph.foregroundColor.toString(), open:glyph.open,
                hover:glyph.hovered, pressed:glyph.pressed,
                sourceText:glyph.contentGlowSource.text,
                offset:glyph.contentGlowSource.anchors.verticalCenterOffset,
                width:glyph.width, height:glyph.height}))
        }
    }
}
