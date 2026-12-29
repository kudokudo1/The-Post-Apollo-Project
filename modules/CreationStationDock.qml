import QtQuick

// Creation Station uses the ordinary module button input and toggle signal.
// The actual workspace owner supplies the open state and handles the toggle.
ProjectorDock {
    objectName: "creationStationDock"
    buttonObjectName: "postApolloCreationStationButton"
    rearGlowObjectName: "creationStationDockSpectralRear"
    frontGlowObjectName: "creationStationDockSpectralFront"
    entryAccessibleName: "Creation Station"
    entryDescription: "Open the Post Apollo Creation Station"
    artworkSource: Qt.resolvedUrl("../assets/creation/creation-station-chair.svg")
    artworkInset: 2
    buttonInteractive: true
}
