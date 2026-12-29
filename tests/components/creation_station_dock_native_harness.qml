import QtQuick
import "../../modules" as Modules
import "../../widgets" as Widgets

Window {
    width: 440
    height: 380
    visible: true
    color: "#16051F"
    property int projectorClicks: 0
    property int creationClicks: 0
    property bool creationOpen: false

    Modules.ProjectorDock {
        id: projector
        x: 15
        y: 15
        onToggleRequested: { projectorClicks++; menuOpen = !menuOpen }
    }
    Modules.CreationStationDock {
        id: creation
        x: 125
        y: 15
        menuOpen: creationOpen
        onToggleRequested: { creationClicks++; creationOpen = !creationOpen }
    }
    Widgets.CreationStationSurface {
        id: workspace
        x: 15; y: 100; width: 360; height: 240
        menuOpen: creationOpen
        onCloseRequested: creationOpen = false
    }
}
