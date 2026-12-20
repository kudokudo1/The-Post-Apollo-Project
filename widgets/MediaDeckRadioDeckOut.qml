import QtQuick

// Radio uses the same physical Deck Out and lease client. The existing
// explicitly selected PX-6 speaker is independently verified by the backend.
MediaDeckLibraryDeckOut {
    id: route
    required property var program
    required property bool deckOutAttached
    required property bool radioSelected
    required property bool libraryInUse
    readonly property bool programSeated: program?.initialSocket === "receiver:send-2"
        && program?.secondInitialSocket === "px6:rad-in"
        && program.endpointA?.socketKey === program.initialSocket && program.endpointA?.hasClaim
        && program.endpointB?.socketKey === program.secondInitialSocket && program.endpointB?.hasClaim
        && (!!program.endpointA?.fitted || !!program.endpointA?.coveredEvidence)
        && (!!program.endpointB?.fitted || !!program.endpointB?.coveredEvidence)
    radio: true
    mayAttach: open && radioSelected && deckOutAttached && programSeated && !libraryInUse
    onProgramSeatedChanged: if (!programSeated && socket) clear()
}
