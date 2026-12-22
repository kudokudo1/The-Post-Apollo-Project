import QtQuick

// Radio uses the same physical Deck Out and lease client. The existing
// explicitly selected PX-6 speaker is independently verified by the backend.
MediaDeckLibraryDeckOut {
    id: route
    required property var program
    required property var deckOutCord
    required property bool deckOutAttached
    required property bool radioSelected
    required property bool libraryInUse
    readonly property bool programSeated: program?.initialSocket === "receiver:send-2"
        && program?.secondInitialSocket === "px6:rad-in"
        && program.endpointA?.socketKey === program.initialSocket && program.endpointA?.hasClaim
        && program.endpointB?.socketKey === program.secondInitialSocket && program.endpointB?.hasClaim
        && !program.endpointA?.pulled && !program.endpointB?.pulled
        && (!!program.endpointA?.fitted || !!program.endpointA?.coveredEvidence)
        && (!!program.endpointB?.fitted || !!program.endpointB?.coveredEvidence)
    radio: true
    mayAttach: open && radioSelected && deckOutAttached && programSeated && !libraryInUse
    onProgramSeatedChanged: if (!programSeated && socket) clear()

    // The steady-state bindings above may only revoke a lease. Only a
    // deliberate drop onto this paired cord's original jacks may restore it.
    function requestFromProgramDrop(head, acceptedSocket, launcherPickup) {
        return route.requestExactProgramDrop(route.program, route.deckOutCord,
            head, acceptedSocket, launcherPickup);
    }
    Connections {
        target: route.program
        function onCableHeadReleased(head, acceptedSocket, launcherPickup) {
            route.requestFromProgramDrop(head, acceptedSocket, launcherPickup);
        }
    }
}
