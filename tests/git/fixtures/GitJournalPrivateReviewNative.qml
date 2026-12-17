import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Io
import "widgets"

ShellRoot {
    id: h
    readonly property string token: Quickshell.env("GITW_PRIVATE_FIXTURE_TOKEN")
    readonly property string epoch: Quickshell.env("GITW_PRIVATE_FIXTURE_EPOCH")
    property int serial: 0
    property int route: 1
    property int tick: 0
    property int stage: 0
    property var rows: []
    property var document: null
    property var first: null
    property int generation: 0
    property int total: 0
    property int listTicket: 0
    property int detailTicket: 0
    property string error: ""
    property bool success: false

    function require(ok, why) {
        if (!ok) { console.error("PRIVATE_REVIEW_FAIL " + why); Qt.exit(1); }
        return ok;
    }
    function send(operation, data) {
        const req = Object.assign({operation: operation, requestId: ++serial, route: route}, data || {});
        transport.write(JSON.stringify({epoch: epoch, token: token, review: req}) + "\n");
        transport.flush();
        return serial;
    }
    function requestDetail(row) {
        document = null;
        detailTicket = send("detail", {index: row.sourceIndex, key: row.key, generation: generation});
    }

    Socket {
        id: transport
        connected: true
        path: Quickshell.env("GITW_PRIVATE_FIXTURE_SOCKET")
        parser: SplitParser {
            onRead: text => {
                if (!h.require(text.length <= 48 * 1024 && !text.includes("PRIVATE_SENTINEL"),
                        "bounded reply contains no raw record material")) return;
                const packet = JSON.parse(text);
                const msg = packet.review;
                if (packet.epoch !== h.epoch || !msg || msg.route !== h.route || !view.visible) return;
                if (msg.operation === "list" && msg.requestId === h.listTicket) {
                    h.listTicket = 0;
                    if (!h.require(!msg.result.error && Array.isArray(msg.result.rows),
                            msg.result.error || "invalid list")) return;
                    h.rows = msg.result.rows;
                    h.total = msg.result.total;
                    h.generation = msg.result.generation;
                }
                if (msg.operation === "detail" && msg.requestId === h.detailTicket) {
                    h.detailTicket = 0;
                    h.error = msg.result.error || "";
                    h.document = msg.result.record || null;
                }
            }
        }
    }

    Window {
        width: 900; height: 650; visible: true
        QtObject {
            id: adapter
            function reviewRows() { return h.rows; }
            function reviewUndoSelectionAt(index, id) {
                return h.document && h.document.id === id && index === view.selectedIndex
                    ? {record:h.document, selection:null} : null;
            }
        }
        QtObject {
            id: recovery
            property bool busy: false
            function preview(record) { return {allowed:false, strategy:"REFUSE", reason:"WORKER UNDO HELD"}; }
        }
        GitOperationsView {
            id: view
            visible: false
            anchors.fill: parent
            operationJournal: adapter
            recoveryService: recovery
        }
    }

    Timer {
        interval: 40; running: true; repeat: true
        onTriggered: {
            if (++h.tick > 250) { h.require(false, "deadline " + h.stage + " " + h.error); return; }
            if (!transport.connected) return;
            if (h.stage === 0 && h.tick > 10) {
                if (!h.require(h.serial === 0 && view.entries.length === 0, "hidden Operations runs no list/detail")) return;
                view.visible = true;
                h.listTicket = h.send("list");
                h.stage = 1;
            } else if (h.stage === 1 && h.rows.length) {
                if (!h.require(view.entries.length === 32 && h.total === 45 && h.generation === 7
                        && h.rows[0].status === "RUNNING", "bounded rows, total, exact generation, no repair")) return;
                h.first = h.rows[0];
                h.requestDetail(h.first);
                h.stage = 2;
            } else if (h.stage === 2 && h.document) {
                if (!h.require(view.selectedRecord && view.selectedRecord.before.branch === "main"
                        && !view.selectedReview.selection && !view.selectedPreview.allowed,
                        "real Operations receives allowed fields and no execution grant")) return;
                h.requestDetail(h.first);
                // Supersede the in-flight detail without letting a packet
                // from the old route repopulate the reopened view.
                h.send("close");
                ++h.route;
                view.visible = false;
                h.rows = [];
                h.document = null;
                h.stage = 3;
            } else if (h.stage === 3) {
                if (!h.require(view.entries.length === 0 && !view.selectedRecord && !h.document,
                        "hidden route stays cleared despite late detail")) return;
                ++h.route;
                view.visible = true;
                h.listTicket = h.send("list");
                h.stage = 4;
            } else if (h.stage === 4 && h.rows.length) {
                if (!h.require(h.rows[0].id === h.first.id && h.rows[0].key !== h.first.key,
                        "reused ID at new route receives a distinct slot")) return;
                h.requestDetail(h.first);
                h.stage = 5;
            } else if (h.stage === 5 && h.error) {
                if (!h.require(h.error === "REVIEW SELECTION IS STALE" && !view.selectedRecord,
                        "old route selector cannot resolve an equal current id")) return;
                h.error = "";
                h.detailTicket = h.send("detail", {index:0, key:h.rows[0].key, generation:h.generation-1});
                h.stage = 6;
            } else if (h.stage === 6 && h.error) {
                if (!h.require(h.error === "REVIEW SELECTION IS STALE", "wrong checkpoint generation refused")) return;
                h.error = "";
                h.requestDetail(h.rows[0]);
                h.stage = 7;
            } else if (h.stage === 7 && h.document) {
                if (!h.require(view.selectedRecord && !view.selectedReview.selection, "fresh re-open resolves bounded detail")) return;
                console.warn("PRIVATE_REVIEW_NATIVE_PASS");
                Qt.exit(0);
            }
        }
    }
}
