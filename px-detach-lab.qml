import QtQuick
import Quickshell
import "widgets"

// Optional reduced test config; the main Hi-Fi entrypoint also exposes detach.
ShellRoot {
    MediaDeckW {
        menuOpen: true
        pxNativeDetachAvailable: true
        selectedOutput: Quickshell.screens[0] ?? null
        anchors { top: true; left: true }
    }
}
