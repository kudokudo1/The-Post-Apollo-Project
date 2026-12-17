import QtQuick
import Quickshell
import Quickshell.Io
import "services/git"

ShellRoot {
    id: fixture
    readonly property string session: Quickshell.env("GITW_PRIVATE_BROKER_SESSION")
    readonly property string epoch: Quickshell.env("GITW_PRIVATE_FIXTURE_EPOCH")
    readonly property string mode: Quickshell.env("GITW_PRIVATE_BROKER_MODE")
    property bool accepted: false
    property bool released: false

    function require(ok, code) {
        if (!ok) { console.error("PRIVATE_QT_BROKER_FAIL " + code); Qt.exit(1); }
        return ok;
    }

    GitJournalClientCore {
        id: client
        writerKind: "WORKER"
        repositoryPath: Quickshell.env("GITW_PRIVATE_FIXTURE_REPO")
        selectionEpoch: 7
        writerComponent: Component {
            Scope {
                // This boundary owns no write routes. The mounted actual
                // journal facade remains held with no inline fallback.
                function requestJournal(ticket, request) { return false; }
                signal journalTransportLost()
                Process {
                    id: broker
                    stdinEnabled: true
                    command: ["/usr/bin/python3", "-I", "-B", Quickshell.shellPath("gitw_private_qt_broker.py")]
                    running: true
                    onStarted: write(JSON.stringify({verb: "ADMIT", sequence: 1,
                        session: fixture.mode === "wrong-session" ? "wrong" : fixture.session}) + "\n")
                    stdout: SplitParser {
                        onRead: text => {
                            if (!fixture.require(text.length <= 512, "witness framing")) return;
                            const msg = JSON.parse(text);
                            if (msg.type === "HELD") return;
                            if (!fixture.require(msg.session === fixture.session && msg.epoch === fixture.epoch
                                    && msg.brokerPid === broker.processId && msg.write === false, "witness identity")) return;
                            if (msg.type === "ADMITTED") {
                                if (!fixture.require(!fixture.accepted && msg.sequence === 1
                                        && Number.isSafeInteger(msg.workerPid) && msg.workerPid > 0
                                        && Number.isSafeInteger(msg.requesterPid) && msg.requesterPid > 0
                                        && msg.workerStart > 0 && msg.lease === "CHILD_HELD"
                                        && !client.isInline() && !client.ensureLoaded() && client.reviewRows().length === 0
                                        && !client.beginOperation("REFUSED", {repository:client.repositoryPath}, {}),
                                        "exact mount and all legacy writer/read paths held")) return;
                                fixture.accepted = true;
                                console.warn("PRIVATE_QT_BROKER_ADMITTED " + [msg.requesterPid,msg.brokerPid,msg.workerPid,msg.startupUs].join(" "));
                                if (fixture.mode === "clean")
                                    broker.write(JSON.stringify({verb:"RELEASE",sequence:2,session:fixture.session}) + "\n");
                                if (fixture.mode === "wrong-release")
                                    broker.write(JSON.stringify({verb:"RELEASE",sequence:2,session:"different"}) + "\n");
                            } else if (msg.type === "RELEASED") {
                                if (!fixture.require(fixture.accepted && !fixture.released && msg.sequence === 2
                                        && fixture.mode === "clean", "unsolicited release")) return;
                                fixture.released = true;
                            } else fixture.require(false, "unknown reply");
                        }
                    }
                    stderr: StdioCollector {}
                    onExited: (code, status) => {
                        journalTransportLost();
                        if (!fixture.require(client.holdsExternal() && !client.isInline()
                            && client.storageError.includes("NO FALLBACK"), "loss must hold mounted facade")) return;
                        if (fixture.mode === "clean") {
                            if (!fixture.require(fixture.accepted && fixture.released && code === 0 && status === 0,
                                    "exact clean release")) return;
                        } else if (!fixture.require(!fixture.released && code !== 0
                                   && fixture.accepted === (fixture.mode !== "wrong-session"),
                                   "refusal or crash state")) return;
                        console.warn("PRIVATE_QT_BROKER_PASS " + fixture.mode);
                        Qt.exit(0);
                    }
                }
            }
        }
    }
    Timer { interval: 12000; running: true; onTriggered: fixture.require(false, "timeout") }
}
