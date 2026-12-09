import Quickshell
import QtQuick
import QtQuick.Effects
import Quickshell.Wayland
import "../components"

// TOMOGRAPH // Standalone bottom-left dock module, immediately beside Trash.
// The button follows ordinary dock open/close behavior. The window owns
// its panel frame and close controls; service inventory is deferred.
PanelWindow {
    id: tomographDock
    objectName: "tomographDock"
    property bool menuOpen: false
    // Expose the button's actual border identity to the associated widget.
    readonly property color tomographBorderColor: tomographButton.idleBorderColor
    signal toggleRequested()

    anchors {
        top: false
        bottom: true
        left: true
        right: false
    }

    // Trash's visible 50x50 face occupies screen x=25..75 and ends 20px
    // above the bottom. Tomograph begins at x=83: an 8px dock-family gap.
    margins {
        top: 0
        bottom: 10
        left: 73
        right: 0
    }
    implicitWidth: 70
    implicitHeight: 70
    color: "transparent"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    focusable: false

    // No dead window rectangle or panel input over Trash / other widgets.
    mask: Region {
        item: tomographButton
    }

    TomographButton {
        id: tomographButton
        objectName: "postApolloTomographButton"
        x: 10
        y: 10
        width: 50
        height: 50
        selected: tomographDock.menuOpen
        idleBorderColor: Colors.white
        // The standalone dock uses independent native rear halos.
        // Keep the reusable Tomograph artwork and ActionButton inputs intact.
        softGlowEnabled: false
        wideGlowEnabled: false
        perimeterGlowEnabled: false
        Accessible.description: "Open the Post Apollo Tomograph menu"
        onLeftClicked: tomographDock.toggleRequested()
    }

    // Both rear halos sit behind the opaque button, not over its artwork.
    RectangularShadow {
        objectName: "tomographRearSoftGlow"
        anchors.fill: tomographButton
        z: -2
        radius: tomographButton.radius
        blur: 10
        spread: 3
        color: Colors.magenta
        opacity: tomographDock.menuOpen ? 0.86 : tomographButton.pressed
            ? 0.60 : tomographButton.hovered ? 0.50 : 0.40
        visible: tomographButton.visible
    }

    RectangularShadow {
        objectName: "tomographRearWideGlow"
        anchors.fill: tomographButton
        z: -3
        radius: tomographButton.radius
        spread: 10
        color: Colors.magenta
        opacity: tomographDock.menuOpen ? 0.22 : tomographButton.pressed
            ? 0.12 : tomographButton.hovered ? 0.09 : 0.07
        visible: tomographButton.visible
    }

    // Dock-only effect; the reusable TomographButton remains untouched.
    DockPerimeterGlow {
        anchors.fill: tomographButton
        z: 3
        requested: tomographButton.visible
        lineThickness: tomographButton.activeBorderWidth
        perimeterRadius: tomographButton.radius
        glowColor: Colors.cyan
        glowOpacity: tomographDock.menuOpen ? 1.0 : tomographButton.pressed
            ? 0.90 : tomographButton.hovered ? 0.80 : 0.70
    }
}
