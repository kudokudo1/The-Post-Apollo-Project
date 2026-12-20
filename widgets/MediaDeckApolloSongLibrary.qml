import QtQuick

// Deck Out is an ordinary two-ended cable. These hooks consult the real
// Library lease owner; socket geometry never grants audio authority.
MediaDeckApolloSongAnalog {
    id: library
    required property var audioOwner
    required property bool deckOpen
    property rect dockFace: Qt.rect(0,0,0,0)
    function dockSide(second) {
        if (deckOpen || dockFace.width < 36 || dockFace.height < 12) return null;
        const half = dockFace.width / 2;
        return Qt.rect(dockFace.x + (second ? half : 0),dockFace.y,half,dockFace.height);
    }
    // When the deck hides, the Receiver stops publishing a painted row.
    // The real deck launcher is still the Receiver's parent; the shared
    // owner additionally requires a previously witnessed same-screen seat.
    coveredLauncherFor: (socket, head) => head === library.secondId && /^receiver:in-[1-4]$/.test(socket)
        ? library.dockSide(true) : null
    readonly property bool sourceAttached: endpointA.socketKey === initialSocket && endpointA.hasClaim
    cordId: "stock-library-deck-out"
    firstId: "mediaDeckUnderbodyJack"
    secondId: "mediaDeckUnderbodyFreePlug"
    firstName: "mediaDeckJackOutputKey"
    secondName: "mediaDeckUnderbodyFreeGrip"
    ropeName: "mediaDeckUnderbodyFreeLead"
    firstAccessibilityLabel: "Choose dedicated Hi-Fi output"
    secondAccessibilityLabel: "Loose Hi-Fi output plug"
    initialSocket: "hifi:deck-out"
    secondLooseAngle: 180
    allowCoveredPickup: true

    function verifiedLease() {
        const expected = audioOwner?.seatIdentity?.();
        return expected && endpointB.socketKey === expected.socket
            && registry?.reservations?.[secondId] === expected.socket
            && registry?.reservedBy(expected.socket) === secondId ? expected : null;
    }
    pickupEvidence: _head => ({
        owner: library.audioOwner, hidden: !library.deckOpen, heldLease: library.verifiedLease()
    })
    allowDrop: (_head, _candidate, evidence) => {
        if (evidence?.owner !== library.audioOwner && library.audioOwner?.socket) return false;
        if (!evidence?.hidden || !evidence.heldLease) {
            // Do not let a newly appeared or changed audio owner be
            // affected by an older grip begun without its exact proof.
            return !evidence?.hidden || !library.audioOwner?.socket;
        }
        const current = library.verifiedLease(), expected = evidence.heldLease;
        if (!current || current.socket !== expected.socket
                || !library.audioOwner?.matchesSeat?.(expected)) return false;
        if (!library.deckOpen)
            return library.audioOwner.detachClosedSeat(expected);
        library.audioOwner.clear();
        return true;
    }
    onCableHeadMoved: (_head,evidence) => {
        if (!evidence?.hidden && evidence.owner === audioOwner
                && deckOpen && audioOwner?.socket) audioOwner.clear();
    }
    onCableHeadReleased: (head, socket, launcherPickup, evidence) => {
        if (evidence?.owner !== audioOwner || head !== secondId || launcherPickup || !deckOpen || !sourceAttached
                || !/^receiver:in-[1-4]$/.test(socket)
                || registry?.reservations?.[secondId] !== socket
                || registry?.current(socket)?.visible !== true) return;
        audioOwner?.request(socket);
    }
}
