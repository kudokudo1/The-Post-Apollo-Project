import QtQuick
import Quickshell
import "../components"

DockButton {
    id: cpuDock
    // Semantic border // default: existing identity
    borderEnabled: true
    normalBorderColor: Colors.white

    property var cpuPlusWindow
    Accessible.name: cpuPlusWindow ? cpuPlusWindow.displayName : "APOLLO CONSOLE"
    Accessible.description: "Open or close " + Accessible.name
    readonly property bool menuOpen:
        cpuPlusWindow && cpuPlusWindow.menuOpen

    // Session-wide hardware services are injected by shell.qml. CPU++ can
    // build its own view/controller state without duplicating polling or PWM
    // ownership.
    property var systemTelemetry: null
    property var fanControl: null

    implicitHeight: 50
    implicitWidth: 70

    open: menuOpen

    normalForegroundColor: Colors.white
    hoverForegroundColor: Colors.white
    pressedForegroundColor: Colors.white

    normalContentGlowColor: Colors.cyan
    hoverContentGlowColor: Colors.orange
    pressedContentGlowColor: Colors.magenta

    normalDockGlowColor: Colors.cyan
    hoverDockGlowColor: Colors.orange
    pressedDockGlowColor: Colors.magenta

    contentGlowSource: consoleArtwork

    ApolloConsoleArtwork {
        id: consoleArtwork
        consoleOwnerOpen: cpuDock.menuOpen
        anchors.centerIn: parent
        width: Math.max(0, Math.min(parent.width - 12, parent.height - 8, 42))
        height: width
    }

    onLeftClicked: {
        if (cpuPlusWindow)
            cpuPlusWindow.toggle();
    }
}
