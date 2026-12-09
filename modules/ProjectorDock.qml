import Quickshell
import QtQuick
import Quickshell.Wayland
import "../components"

// PROJECTOR // Standalone bottom-left dock module, immediately beside Tomograph.
// The button follows ordinary dock open/close behavior. The window owns
// its panel frame, resizing and close controls; the contextual dictionary
// remains empty until operator-authored meanings are available.
PanelWindow {
    id: projectorDock
    objectName: "projectorDock"
    property bool menuOpen: false
    // Expose the button's actual border identity to the associated widget.
    readonly property color projectorBorderColor: projectorButton.idleBorderColor
    signal toggleRequested()

    anchors {
        top: false
        bottom: true
        left: true
        right: false
    }

    // Trash's visible 50x50 face occupies screen x=25..75 and ends 20px
    // above the bottom. Tomograph begins at x=83; Projector at x=141.
    margins {
        top: 0
        bottom: 10
        left: 131
        right: 0
    }
    implicitWidth: 70
    implicitHeight: 70
    color: "transparent"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    focusable: false

    // No dead window rectangle or panel input over Trash / other widgets.
    mask: Region {
        item: projectorButton
    }

    ProjectorButton {
        id: projectorButton
        objectName: "postApolloProjectorButton"
        x: 10
        y: 10
        width: 50
        height: 50
        selected: projectorDock.menuOpen
        // Border + glow take the Prism button's border color (PrismButton
        // idleBorderColor: white). Hover/press/open keep the ActionButton rules.
        idleBorderColor: Colors.white
        idleSoftGlowColor: Colors.white
        Accessible.description: "Open the Post Apollo Projector menu"
        onLeftClicked: projectorDock.toggleRequested()
    }
}
