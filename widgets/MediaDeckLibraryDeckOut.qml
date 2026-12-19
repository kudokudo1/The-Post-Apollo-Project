import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: patch
    required property string libraryPeer
    required property bool open
    required property bool mayAttach
    property string socket: ""
    property string status: ""
    property string leasePeer: ""
    property int ticket: 0
    function request(destination) {
        if (!patch.mayAttach || !/^[1-9][0-9]*:[1-9][0-9]*$/.test(libraryPeer)) return false;
        if (!/^receiver:in-[1-4]$/.test(destination)) return false;
        patch.clear();
        socket = destination;
        leasePeer = libraryPeer;
        status = "DECK OUT / VERIFYING RECEIVER";
        launch();
        return true;
    }
    function launch() {
        if (!socket || !open || leasePeer !== libraryPeer || worker.running) return;
        worker.ticket = patch.ticket;
        worker.failureReported = false;
        worker.exec(["/usr/bin/python3", "-B",
            Quickshell.shellPath("scripts/media/hifi_deck_out_lease.py"), leasePeer, socket]);
    }
    function clear() {
        ++ticket;
        socket = "";
        leasePeer = "";
        status = "";
        worker.running = false;
    }
    onOpenChanged: if (!open) clear()
    onLibraryPeerChanged: if (leasePeer && leasePeer !== libraryPeer) clear()

    Process {
        id: worker
        property int ticket: -1
        property bool failureReported: false
        stdout: SplitParser {
            onRead: line => {
                if (worker.ticket !== patch.ticket) return;
                let report;
                try { report = JSON.parse(line); } catch (_) { return; }
                if (report.state === "failed") {
                    worker.failureReported = true;
                    patch.status = "DECK OUT / " + (report.message || "PATCH UNAVAILABLE");
                } else if (report.state === "linked")
                    patch.status = "DECK OUT / RECEIVER " + patch.socket.slice(-1);
                else if (report.state === "waiting")
                    patch.status = "DECK OUT / PATCHED · WAITING FOR LIBRARY PLAYBACK";
            }
        }
        onExited: {
            if (worker.ticket === patch.ticket) {
                patch.socket = "";
                patch.leasePeer = "";
                if (!worker.failureReported)
                    patch.status = "DECK OUT / PATCH DISCONNECTED";
            } else {
                Qt.callLater(patch.launch);
            }
        }
    }
}
