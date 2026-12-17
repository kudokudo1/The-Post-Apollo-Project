import QtQuick
import Quickshell
import Quickshell.Io
import "services/git"
import "GitJournalPrivateReview.js" as Review
import "services/git/GitJournalDelta.js" as Delta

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
    readonly property bool brokerOnly: Quickshell.env("GITW_PRIVATE_FIXTURE_BROKER_ONLY") === "1"
    property bool brokerAdmitted: false
    readonly property bool brokerPull: brokerOnly && Quickshell.env("GITW_PRIVATE_FIXTURE_BROKER_PULL") === "1"
    readonly property bool usePrepared: brokerPull && Quickshell.env("GITW_FIXTURE_PREPARED_PULL") === "1"
    property var preparation: null
    property double lastRequest: 0
    property var active: null
    property double reviewRevision: 0
    readonly property bool readOnlyReviewFixture: Quickshell.env("GITW_PRIVATE_FIXTURE_REVIEW_ONLY") === "1"
    readonly property int reviewDeadlineMs: readOnlyReviewFixture
        && Quickshell.env("GITW_PRIVATE_FIXTURE_REVIEW_FAST_EXPIRE") === "1" ? 1500 : 30000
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

            property double lastReview: 0
            property bool brokerActor: false
            property var review: null

            function sendReview(request, result) {
                let payload = JSON.stringify({epoch: worker.epoch, review: {requestId: request.requestId,
                    route: request.route, operation: request.operation, result: result}});
                const cap = request.operation === "list" ? 48 * 1024 : 4096;
                if (payload.length * 3 > cap) {
                    payload = JSON.stringify({epoch: worker.epoch, review: {requestId: request.requestId,
                        route: request.route, operation: request.operation, result: {error: "REVIEW PROJECTION TOO LARGE"}}});
                }
                console.warn("PRIVATE_REVIEW_" + request.operation + " " + payload.length);
                write(payload + "\n");
                flush();
            }

            function receiveReview(request) {
                if (!request || !Number.isSafeInteger(request.requestId) || request.requestId !== lastReview + 1
                        || !Number.isSafeInteger(request.route) || request.route <= 0
                        || (request.operation !== "list" && request.operation !== "detail" && request.operation !== "close")) {
                    connected = false;
                    return;
                }
                lastReview = request.requestId;
                if (request.operation === "close") {
                    review = null;
                    return;
                }
                if (request.operation === "list") {
                    review = null;
                    if (worker.active || !journal.observeManagedForReview()) {
                        sendReview(request, {error: "REVIEW OWNER NOT READY"});
                        return;
                    }
                    const generation = journal.checkpointGeneration;
                    const revision = worker.reviewRevision;
                    const prefix = worker.epoch + ":" + generation + ":" + revision + ":" + request.requestId;
                    const page = Review.browse(journal.entries, worker.repo, prefix);
                    review = {generation: generation, revision: revision, route: request.route, slots: page.slots, issuedAt: Date.now()};
                    sendReview(request, {rows: page.rows, total: page.total, generation: generation});
                    return;
                }
                const slot = review && Number.isSafeInteger(request.index) ? review.slots[request.index] : null;
                const age = review ? Date.now() - review.issuedAt : -1;
                if (!slot || age < 0 || age > worker.reviewDeadlineMs || worker.active || review.route !== request.route || request.generation !== review.generation
                        || review.generation !== journal.checkpointGeneration || review.revision !== worker.reviewRevision
                        || request.key !== slot.key || journal.entries[slot.index] !== slot.record
                        || slot.record.id !== slot.exactId || slot.record.repository !== worker.repo) {
                    sendReview(request, {error: "REVIEW SELECTION IS STALE"});
                    return;
                }
                sendReview(request, {record: Review.detail(slot.record)});
            }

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

                    if (worker.brokerOnly && !connection.brokerActor) {
                        const probe = message.actor;
                        if (text.length > 512 || worker.brokerAdmitted || typeof probe !== "string"
                                || !/^[a-f0-9]{48}$/.test(probe)) {
                            connection.connected = false;
                            return;
                        }
                        worker.brokerAdmitted = true;
                        connection.brokerActor = true;
                        connection.write(JSON.stringify({type: "ACTOR", challenge: probe,
                            epoch: worker.epoch, write: false}) + "\n");
                        connection.flush();
                        return;
                    }

                    if (worker.usePrepared && message.prepare) {
                        if (text.length > 1024 * 1024 || worker.preparation || journal.loadRequested || worker.active
                                || message.prepare.repository !== worker.repo
                                || !Number.isSafeInteger(message.prepare.selection)
                                || !Number.isSafeInteger(message.prepare.generation)
                                || typeof message.prepare.nonce !== "string") {
                            connection.connected = false;
                            return;
                        }
                        // Fixture-only activation seam. Preserve the exact
                        // FileView paths across an observation/promotion so
                        // they cannot load a second huge QML graph.
                        const prep = message.prepare;
                        if (prep.projected === true) {
                            const projection = message.projection;
                            if (!projection || !Array.isArray(projection.rows) || projection.rows.length > journal.maxEntries
                                    || !Array.isArray(projection.deltas) || projection.deltas.length >= journal.maxDeltaRecords - 1) {
                                connection.connected = false;
                                return;
                            }
                            journal.checkpointWritesProhibited = true;
                            journal.checkpointGeneration = prep.generation;
                            journal.deltaActive = true;
                            journal.deltaRecords = projection.deltas;
                            journal.entries = Delta.overlay(projection.rows, projection.deltas, journal.maxEntries);
                        } else {
                            journal.observingManaged = true;
                            if (journal.load(true) !== true) {
                                connection.connected = false;
                                return;
                            }
                        }
                        if (journal.checkpointGeneration !== prep.generation
                                || journal.entries.some(r => r.status === "RUNNING" && !Boolean((r.metadata || {}).durableSession))) {
                            connection.connected = false;
                            return;
                        }
                        worker.preparation = prep;
                        connection.write(JSON.stringify({type:"PREPARED", epoch:worker.epoch,
                            prepare:prep, writes:false}) + "\n");
                        connection.flush();
                        return;
                    }

                    if (worker.brokerOnly && (!worker.brokerPull || !ticket || ticket.action !== "pull")) {
                        connection.connected = false;
                        return;
                    }

                    if (Object.prototype.hasOwnProperty.call(message, "review")) {
                        if (text.length > 2048) { connection.connected = false; return; }
                        connection.receiveReview(message.review);
                        return;
                    }

                    if (worker.readOnlyReviewFixture) { connection.connected = false; return; }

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
                    if (worker.usePrepared && ticket.phase === "BEFORE") {
                        const prep = worker.preparation;
                        if (!prep || journal.loadRequested || journal.storageReady || journal.checkpointGeneration !== prep.generation
                                || prep.selection !== ticket.epoch || prep.repository !== ticket.repository
                                || !message.metadata || message.metadata.preparedNonce !== prep.nonce) {
                            connection.connected = false;
                            return;
                        }
                        worker.preparation = null;
                        journal.loadRequested = true;
                        journal.observingManaged = false;
                        journal.storageReady = true;
                        if (prep.projected === true && (journal.persist() !== false || journal.storageReady
                                || !journal.storageError.includes("PROJECTED OWNER CANNOT WRITE CHECKPOINT"))) {
                            connection.connected = false;
                            return;
                        }
                        if (prep.projected === true) {
                            // Exercise the fail-closed checkpoint guard on
                            // this exact owner BEFORE arming a real mutation.
                            journal.storageError = "";
                            journal.storageReady = true;
                        }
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
                    if (acknowledged) ++worker.reviewRevision;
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
