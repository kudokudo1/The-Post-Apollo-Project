import QtQuick
import "../../modules" as Modules

Window {
    width: 280
    height: 100
    visible: true
    color: "#16051F"
    property int projectorClicks: 0
    property int creationClicks: 0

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
        onToggleRequested: creationClicks++
    }
}
