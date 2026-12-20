import QtQuick

// The PX-7 plug is the source end. Only its actual mate may route to REC
// or a Receiver input, and only while this source really owns replay-out.
MediaDeckApolloSongAnalog {
    id: recorder
    required property var replayOwner
    required property bool deckOpen
    property bool speakerAttached: true
    property bool liveMode: false
    property rect dockFace: Qt.rect(0,0,0,0)
    readonly property bool sourceAttached: endpointA.socketKey === initialSocket && endpointA.hasClaim
    readonly property bool directPair: sourceAttached && endpointB.socketKey === secondInitialSocket
        && endpointB.hasClaim && speakerAttached && !liveMode
    cordId: "stock-recorder"
    firstId: "mediaDeckRecorderTopJack35mm"
    secondId: "mediaDeckPx6TopInputPlug_4"
    firstName: "mediaDeckPx7OutputJack"
    secondName: "mediaDeckPx6SourceJackDrag_4"
    ropeName: "mediaDeckPx7ToPx6Cable"
    firstAccessibilityLabel: "Choose PX-7 playback output"
    secondAccessibilityLabel: "PX-6 REC or Receiver input cable plug"
    initialSocket: "px7:replay-out"
    secondInitialSocket: "px6:rec-in"
    allowCoveredPickup: true
    function dockSide(second) {
        if (deckOpen || dockFace.width < 36 || dockFace.height < 12) return null;
        const half = dockFace.width / 2;
        return Qt.rect(dockFace.x + (second ? half : 0),dockFace.y,half,dockFace.height);
    }
    coveredLauncherFor: (socket, head) => head === recorder.secondId && /^receiver:in-[1-4]$/.test(socket)
        ? recorder.dockSide(true) : null

    function verifiedReceiver() {
        const epoch = replayOwner?.receiverSeatIdentity?.();
        return sourceAttached && epoch && endpointB.socketKey === epoch.socket
            && registry?.reservations?.[secondId] === epoch.socket
            && registry?.reservedBy(epoch.socket) === secondId ? epoch : null;
    }
    pickupEvidence: _head => ({
        hidden: !recorder.deckOpen, receiver: recorder.verifiedReceiver(),
        directKey: recorder.directPair ? recorder.replayOwner?.recorderRouteKey ?? "" : "",
        detachedByMotion: false
    })
    onCableHeadMoved: (head,evidence) => {
        // A real attempted source withdrawal stops the old route; a
        // closed/reveal drag requires the accepted exact drop instead.
        if (head !== firstId || !deckOpen || evidence?.hidden || evidence?.detachedByMotion) return;
        if (evidence.receiver && replayOwner?.matchesReceiverSeat(evidence.receiver)
                && verifiedReceiver() && replayOwner.unplug()) evidence.detachedByMotion = true;
        else if (evidence.directKey && replayOwner?.recorderRouteKey === evidence.directKey
                && directPair && replayOwner.unplugRecorderInput()) evidence.detachedByMotion = true;
    }
    allowDrop: (head, candidate, evidence) => {
        const owner = recorder.replayOwner;
        if (!owner) return false;
        if (owner.slot >= 0 && !owner.recorderRoute) {
            const proof = evidence?.receiver;
            if (!proof || !recorder.verifiedReceiver() || !owner.matchesReceiverSeat(proof)) return false;
            if (head === recorder.secondId && candidate === proof.socket) return true;
            return recorder.deckOpen ? owner.unplug() : owner.detachClosedReceiverSeat(proof);
        }
        if (owner.recorderRouteKey) {
            if (owner.recorderRouteKey !== evidence?.directKey || !recorder.directPair) return false;
            if (candidate === (head === recorder.firstId ? recorder.initialSocket : recorder.secondInitialSocket))
                return true;
            if (!recorder.deckOpen && (!owner.transportPanelClosed || owner.replay)) return false;
            return owner.unplugRecorderInput();
        }
        return true;
    }
    onCableHeadReleased: (head, socket, launcherPickup) => {
        if (!deckOpen || launcherPickup || !sourceAttached || liveMode || !endpointA.fitted) return;
        if (head === firstId && socket !== initialSocket) return;
        const destination = endpointB.socketKey;
        if (directPair && endpointB.fitted) {
            if (replayOwner?.recorderInput) replayOwner.attachRecorderInput();
            return;
        }
        if (!/^receiver:in-[1-4]$/.test(destination) || !endpointB.fitted
                || registry?.reservations?.[secondId] !== destination
                || registry?.current(destination)?.visible !== true) return;
        replayOwner?.attach(Number(destination.slice(-1)) - 1);
    }
}
