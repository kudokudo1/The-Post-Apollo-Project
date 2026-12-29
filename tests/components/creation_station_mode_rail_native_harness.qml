import QtQuick
import "../../modules" as Modules
import "../../widgets" as Widgets
import "../../components" as Shared

Window {
    id: scene
    width: 1340
    height: 380
    visible: true
    color: "#16051F"
    property bool creationOpen: false
    property bool musicOpen: false
    property int workshopWidth: 860
    property int workshopHeight: 240
    property var archiveOwner: null
    property string paletteCatalogJson: ""
    readonly property var paletteCatalogSnapshot: paletteCatalogJson.length ? JSON.parse(paletteCatalogJson) : null
    readonly property color canonicalRed: Shared.Colors.red
    readonly property color canonicalOrange: Shared.Colors.orange

    Modules.CreationStationDock {
        x: 18; y: 15
        menuOpen: scene.creationOpen
        onToggleRequested: scene.creationOpen = !scene.creationOpen
    }
    Modules.MusicCreationStationDock {
        x: 128; y: 15
        menuOpen: scene.musicOpen
        onToggleRequested: scene.musicOpen = !scene.musicOpen
    }
    function importArchivePicture(serialized) {
        return archiveFixtureSurface.paletteDraftLoader.item.importPictureCandidate(JSON.parse(serialized));
    }
    Widgets.CreationStationSurface {
        id: archiveFixtureSurface
        x: 30; y: 105; width: scene.workshopWidth; height: scene.workshopHeight
        archiveOwner:scene.archiveOwner
        catalogSnapshot:scene.archiveOwner?.snapshot ? JSON.parse(JSON.stringify(scene.archiveOwner.snapshot)) : scene.paletteCatalogSnapshot
        catalogReadState:catalogSnapshot?"ready":"unavailable"
        menuOpen: scene.creationOpen
        onCloseRequested: scene.creationOpen = false
    }
    Widgets.MusicCreationStationSurface {
        x: 920; y: 105; width: 390; height: 240
        menuOpen: scene.musicOpen
        onCloseRequested: scene.musicOpen = false
    }
}
