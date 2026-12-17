import QtQuick
import Quickshell
import Quickshell.Io
import "services/git"

GitJournalClientCore {
    id: journal
    writerKind: "WORKER"
    readonly property string session: Quickshell.env("GITW_PRIVATE_BROKER_SESSION")
    readonly property string epoch: Quickshell.env("GITW_PRIVATE_FIXTURE_EPOCH")
    readonly property bool usePreparation: Quickshell.env("GITW_FIXTURE_PREPARED_PULL") === "1"
    property bool preparationStarted: false
    property bool preparationComplete: false
    property bool preparationLost: false
    property int preparedSelection: -1
    property string prepareNonce: ""
    property bool admitted: false
    property bool released: false
    property int sequence: 0
    property var endpoint: null
    function prepareFixturePull() {
        if (!admitted || !endpoint || preparationStarted) return false;
        preparationStarted = true;
        preparedSelection = selectionEpoch;
        prepareNonce = String(Date.now()) + ":" + String(sequence);
        endpoint.send({verb:"PREPARE_PULL", sequence:++sequence, session:session,
            repository:repositoryPath, selection:preparedSelection, nonce:prepareNonce});
        return true;
    }
    function revokeFixturePreparation() {
        if (endpoint && preparationStarted)
            endpoint.send({verb:"REVOKE_PREPARATION", sequence:++sequence, session:session});
    }
    function release() { if (endpoint) endpoint.release(); }
    function abortFixtureBroker() { if (endpoint) endpoint.abortFixtureBroker(); }
    writerComponent: Component {
        Scope {
            id: transport
            signal externalJournalReceipt(var receipt)
            signal journalTransportLost()
            Component.onCompleted: journal.endpoint = transport
            function send(data) { broker.write(JSON.stringify(data) + "\n"); }
            function requestJournal(ticket, request) {
                if (!journal.admitted || !broker.running || ticket.action !== "pull"
                        || (journal.usePreparation && (!journal.preparationComplete
                            || ticket.epoch !== journal.preparedSelection)))
                    return false;
                send({verb:"PULL_JOURNAL", sequence:++journal.sequence, session:journal.session,
                    ticket:ticket, snapshot:request.snapshot, metadata:request.metadata, preparedNonce:journal.prepareNonce,
                    detail:request.detail, succeeded:request.succeeded});
                return true;
            }
            function abortFixtureBroker() { if (broker.running) broker.signal(9); }
            function release() {
                send({verb:"RELEASE", sequence:++journal.sequence, session:journal.session});
            }
            Process {
                id: broker
                stdinEnabled: true
                running: true
                command: ["/usr/bin/python3", "-I", "-B", Quickshell.shellPath("gitw_private_qt_broker.py")]
                onStarted: transport.send({verb:"ADMIT", sequence:++journal.sequence, session:journal.session})
                stdout: SplitParser {
                    onRead: text => {
                        if (text.length > 4096) return;
                        const msg = JSON.parse(text);
                        if (msg.session !== journal.session || msg.epoch !== journal.epoch
                            || msg.brokerPid !== broker.processId || msg.sequence !== journal.sequence)
                            return;
                        if (msg.type === "ADMITTED" && msg.sequence === 1 && msg.lease === "CHILD_HELD" && msg.write === false) {
                            journal.admitted = true;
                            console.warn("BROKER_PULL_ADMITTED " + msg.workerPid + " " + msg.startupUs + " " + msg.brokerPid);
                        } else if (msg.type === "PREPARED" && journal.usePreparation && journal.preparationStarted) {
                            if (msg.writes !== false || msg.prepare.repository !== journal.repositoryPath
                                    || msg.prepare.selection !== journal.preparedSelection
                                    || journal.selectionEpoch !== journal.preparedSelection
                                    || msg.prepare.nonce !== journal.prepareNonce) {
                                journal.revokeFixturePreparation();
                                return;
                            }
                            journal.preparationComplete = true;
                            console.warn("BROKER_PULL_PREPARED " + msg.prepareUs + " " + msg.prepare.generation);
                            if (msg.prepare.projected === true)
                                console.warn("BROKER_PULL_INDEX " + msg.selected.rows + " " + msg.selected.selectedBytes + " " + msg.selected.selectedSha);
                        } else if (msg.type === "RECEIPT" && journal.admitted) {
                            console.warn("BROKER_PULL_PHASE " + msg.receipt.phase + " " + msg.ownerUs + " " + msg.verifyUs
                                         + " " + msg.preflightUs + " " + msg.verification);
                            transport.externalJournalReceipt(msg.receipt);
                        }
                        else if (msg.type === "RELEASED")
                            journal.released = true;
                    }
                }
                stderr: StdioCollector {}
                onExited: (code, status) => {
                    if (!journal.released) {
                        if (journal.preparationStarted && !journal.preparationComplete)
                            journal.preparationLost = true;
                        transport.journalTransportLost();
                    }
                    journal.admitted = false;
                }
            }
        }
    }
}
