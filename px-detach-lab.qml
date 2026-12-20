import QtQuick
import Quickshell
import "widgets"

// Explicit separate config; the normal shell never opts in.
ShellRoot {
    MediaDeckW {
        menuOpen: true
        pxNativeDetachLab: true
        selectedOutput: Quickshell.screens[0] ?? null
        anchors { top: true; left: true }
    }
}
