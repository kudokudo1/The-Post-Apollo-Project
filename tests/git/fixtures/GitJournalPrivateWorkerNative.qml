import QtQuick
import Quickshell
import Quickshell.Io
import "services/git"

ShellRoot {
    id: worker
    readonly property string fixture: Quickshell.env("GITW_PRIVATE_FIXTURE_ROOT")
    readonly property string repo: Quickshell.env("GITW_PRIVATE_FIXTURE_REPO")
    readonly property string path: Quickshell.env("GITW_PRIVATE_FIXTURE_SOCKET")
    readonly property string epoch: Quickshell.env("GITW_PRIVATE_FIXTURE_EPOCH")
    readonly property string token: Quickshell.env("GITW_PRIVATE_FIXTURE_TOKEN")
    readonly property string fault: Quickshell.env("GITW_PRIVATE_FIXTURE_FAULT")
    readonly property bool isolated:
        fixture.startsWith("/tmp/gitw-private-owner-") && String(Quickshell.dataDir).startsWith(fixture + "/private-data/")
        && repo === fixture + "/local" && path === fixture + "/private.sock"
        && epoch.length === 40 && token.length === 48
    property double lastRequest: 0
    property var active: null
    property bool terminalAcknowledged: false
    property bool retired: false

    // This process is the only writer with access to the fixture data. The
    // desktop's fixture wrapper contains a transport instead of a FileView.
    GitOperationJournalService { id: journal; deferInitialLoad: true; repositoryPath: worker.repo }

    Timer { id: stopAfterFlush; interval: 120; onTriggered: Qt.quit() }
    SocketServer {
        active: worker.isolated
        path: worker.path
        handler: Socket {
            id: connection

            function send(receipt, epoch) {
                write(JSON.stringify({epoch: epoch, receipt: receipt}) + "\n");
                flush();
            }

            parser: SplitParser {
                onRead: text => {
                    if (text.length > 6 * 1024 * 1024) {
                        connection.connected = false;
                        return;
                    }
                    let message;
                    try { message = JSON.parse(text); } catch (_) { connection.connected = false; return; }
                    const ticket = message.ticket;
                    if (worker.retired || message.epoch !== worker.epoch || message.token !== worker.token) {
                        connection.connected = false;
                        return;
                    }

                    // Separate fixture supervisor command; never exposed in
                    // GitJournalClientCore nor available to a normal desktop.
                    if (message.retire === true) {
                        if (worker.active || !worker.terminalAcknowledged) {
                            connection.write("HOLD\n");
                            connection.flush();
                            return;
                        }
                        worker.retired = true;
                        connection.write("RETIRED\n");
                        connection.flush();
                        console.warn("PRIVATE_WRITER_RETIRED " + Date.now());
                        stopAfterFlush.restart();
                        return;
                    }

                    if (!ticket || !Number.isSafeInteger(ticket.requestId)
                            || ticket.requestId !== worker.lastRequest + 1
                            || !Number.isSafeInteger(ticket.epoch) || ticket.epoch < 0
                            || (ticket.action !== "pull" && ticket.action !== "fetch"
                                && ticket.action !== "track-checkout" && ticket.action !== "push")
                            || ticket.repository !== worker.repo || !message.snapshot
                            || message.snapshot.repository !== worker.repo) {
                        connection.connected = false;
                        return;
                    }
                    worker.lastRequest = ticket.requestId;
                    let operationId = ticket.operationId;
                    let acknowledged = false;
                    if (ticket.phase === "BEFORE" && !worker.active && !operationId) {
                        operationId = journal.beginOperation("CONTROL/" + ticket.action.toUpperCase(), message.snapshot, message.metadata);
                        acknowledged = !!operationId;
                        if (acknowledged)
                            worker.active = {operationId:operationId, epoch:ticket.epoch, action:ticket.action};
                    } else if ((ticket.phase === "AFTER" || ticket.phase === "CANCEL")
                            && worker.active && operationId === worker.active.operationId
                            && ticket.epoch === worker.active.epoch && ticket.action === worker.active.action) {
                        acknowledged = ticket.phase === "AFTER" && message.succeeded
                            ? journal.completeOperation(operationId, message.snapshot, message.detail)
                            : journal.failOperation(operationId, message.snapshot, message.detail);
                        if (acknowledged) {
                            worker.active = null;
                            worker.terminalAcknowledged = true;
                        }
                    }
                    const receipt = {requestId:ticket.requestId,phase:ticket.phase,action:ticket.action,repository:ticket.repository,
                        epoch:ticket.epoch,operationId:operationId,acknowledged:acknowledged,error:journal.storageError,
                        profile:journal.lastMutationProfile,encodeMs:journal.lastPersistSerializationMs,
                        writeMs:journal.lastPersistWriteMs};
                    console.warn("PRIVATE_WRITER_ACK " + ticket.phase + " " + acknowledged + " " + Date.now());
                    if (ticket.phase === "BEFORE" && worker.fault === "disconnect") {
                        stopAfterFlush.restart();
                        return;
                    }
                    if (ticket.phase === "BEFORE" && worker.fault === "timeout") {
                        // Deliver only deliberately bad process/selection epochs,
                        // even though the private writer actually saved BEFORE.
                        connection.send(receipt, worker.epoch + "-stale");
                        connection.send(Object.assign({}, receipt, {epoch:ticket.epoch + 1}), worker.epoch);
                        connection.send(Object.assign({}, receipt, {action:ticket.action === "fetch" ? "pull" : "fetch"}), worker.epoch);
                        return;
                    }
                    connection.send(receipt, worker.epoch);
                    if (worker.fault === "replay")
                        connection.send(receipt, worker.epoch);
                }
            }
        }
    }
    Component.onCompleted: {
        if (!isolated) {
            console.error("PRIVATE_WRITER_OUTSIDE_FIXTURE");
            Qt.exit(2);
        } else {
            console.warn("PRIVATE_WRITER_DATA " + Quickshell.dataDir);
        }
    }
}
