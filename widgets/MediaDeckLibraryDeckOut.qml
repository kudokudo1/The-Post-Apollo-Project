import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: patch
    required property string libraryPeer
    property bool radio: false
    property bool weather: false
    property bool librarySpeaker: false
    property var libraryProgram: null
    readonly property bool libraryProgramSeated: libraryProgram?.initialSocket === "receiver:send-1"
        && libraryProgram?.secondInitialSocket === "px6:lib-in"
        && libraryProgram.endpointA?.socketKey === libraryProgram.initialSocket && libraryProgram.endpointA?.hasClaim
        && libraryProgram.endpointB?.socketKey === libraryProgram.secondInitialSocket && libraryProgram.endpointB?.hasClaim
        && (!!libraryProgram.endpointA?.fitted || !!libraryProgram.endpointA?.coveredEvidence)
        && (!!libraryProgram.endpointB?.fitted || !!libraryProgram.endpointB?.coveredEvidence)
    readonly property string label: weather ? "WEATHER → PX-6 WX" : radio ? "RADIO → PX-6 RAD"
        : librarySpeaker ? "LIBRARY → PX-6 LIB" : "DECK OUT"
    onLibraryProgramSeatedChanged: if (librarySpeaker && !libraryProgramSeated && socket) clear()
    onLibrarySpeakerChanged: if (socket) clear()
    required property bool open
    required property bool mayAttach
    property string socket: ""
    property string status: ""
    property string leasePeer: ""
    // A visual seat is not authority. Only an exact backend reply can retain
    // this lease after the PanelWindow is hidden.
    property bool confirmed: false
    readonly property bool observeWhileHidden: confirmed && !!socket
    property int ticket: 0
    function request(destination) {
        if (!open || !patch.mayAttach || (librarySpeaker && !libraryProgramSeated) || !/^[1-9][0-9]*:[1-9][0-9]*$/.test(libraryPeer)) return false;
        if (weather ? destination !== "px6:wx-in" : !/^receiver:in-[1-4]$/.test(destination)) return false;
        patch.clear();
        socket = destination;
        leasePeer = libraryPeer;
        status = label + " / VERIFYING RECEIVER";
        launch();
        return true;
    }
    function launch() {
        if (!socket || !open || leasePeer !== libraryPeer || worker.running) return;
        worker.ticket = patch.ticket;
        worker.failureReported = false;
        const args = ["/usr/bin/python3", "-B",
            Quickshell.shellPath("scripts/media/hifi_deck_out_lease.py"), leasePeer, socket];
        if (weather) args.push("--weather");
        else if (radio) args.push("--radio");
        else if (librarySpeaker) args.push("--library-speaker");
        worker.exec(args);
    }
    function seatIdentity() {
        if (!confirmed || !socket || !leasePeer || leasePeer !== libraryPeer
                || !worker.running || worker.ticket !== ticket) return null;
        return {owner: weather ? "weather-wx" : radio ? "radio-deck-out" : librarySpeaker ? "library-px6" : "library-deck-out", socket, epoch: ticket, peer: leasePeer};
    }
    function matchesSeat(expected) {
        const now = seatIdentity();
        return !!now && now.owner === expected?.owner && now.socket === expected.socket
            && now.epoch === expected.epoch && now.peer === expected.peer;
    }
    function detachClosedSeat(expected) {
        if (open || !matchesSeat(expected)) return false;
        clear();
        return true;
    }
    function clear() {
        ++ticket;
        confirmed = false;
        socket = "";
        leasePeer = "";
        status = "";
        worker.running = false;
    }
    onOpenChanged: if (!open && !confirmed) clear()
    onLibraryPeerChanged: if (leasePeer && leasePeer !== libraryPeer) clear()

    Process {
        id: worker
        stdinEnabled: true
        property int ticket: -1
        property bool failureReported: false
        stdout: SplitParser {
            onRead: line => {
                if (worker.ticket !== patch.ticket) return;
                let report;
                try { report = JSON.parse(line); } catch (_) { return; }
                if (report.state === "failed") {
                    worker.failureReported = true;
                    patch.confirmed = false;
                    patch.status = patch.label + " / " + (report.message || "PATCH UNAVAILABLE");
                } else if ((report.state === "linked" || report.state === "waiting")
                           && report.socket === patch.socket && (patch.open || patch.confirmed)) {
                    patch.confirmed = true;
                    patch.status = report.state === "linked" ? patch.label + (patch.weather ? " / CONNECTED" : " / RECEIVER " + patch.socket.slice(-1))
                        : patch.label + " / PATCHED · WAITING FOR PLAYBACK";
                } else {
                    patch.clear();
                }
            }
        }
        onExited: {
            if (worker.ticket === patch.ticket) {
                patch.confirmed = false;
                patch.socket = "";
                patch.leasePeer = "";
                if (!worker.failureReported)
                    patch.status = patch.label + " / PATCH DISCONNECTED";
            } else {
                Qt.callLater(patch.launch);
            }
        }
    }
}
