import QtQuick

// Creation Station's new physical entry. The owner surface is intentionally
// not designed yet; no click, theme application or editing authority is implied.
ProjectorDock {
    objectName: "creationStationDock"
    buttonObjectName: "postApolloCreationStationButton"
    rearGlowObjectName: "creationStationDockSpectralRear"
    frontGlowObjectName: "creationStationDockSpectralFront"
    entryAccessibleName: "Creation Station"
    entryDescription: "Creation Station — workspace not yet connected"
    artworkSource: Qt.resolvedUrl("../assets/creation/creation-station-chair.svg")
    buttonInteractive: false
}
