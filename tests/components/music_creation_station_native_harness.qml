import QtQuick
import "../../modules" as Modules
import "../../widgets" as Widgets

Window {
    id: scene
    width: 880
    height: 380
    visible: true
    color: "#16051F"
    property int projectorClicks: 0
    property int creationClicks: 0
    property int musicClicks: 0
    property bool creationOpen: false
    property bool musicOpen: false
    property string playbackState: "stopped"

    Modules.ProjectorDock {
        x: 15; y: 15
        onToggleRequested: { scene.projectorClicks++; menuOpen = !menuOpen }
    }
    Modules.CreationStationDock {
        x: 125; y: 15
        menuOpen: scene.creationOpen
        onToggleRequested: { scene.creationClicks++; scene.creationOpen = !scene.creationOpen }
    }
    Modules.MusicCreationStationDock {
        x: 235; y: 15
        menuOpen: scene.musicOpen
        blueMode: scene.playbackState === "playing"
        onToggleRequested: { scene.musicClicks++; scene.musicOpen = !scene.musicOpen }
    }
    Widgets.CreationStationSurface {
        x: 15; y: 100; width: 410; height: 240
        menuOpen: scene.creationOpen
        onCloseRequested: scene.creationOpen = false
    }
    Widgets.MusicCreationStationSurface {
        x: 455; y: 100; width: 410; height: 240
        menuOpen: scene.musicOpen
        onCloseRequested: scene.musicOpen = false
    }
}
