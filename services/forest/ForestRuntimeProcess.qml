import QtQuick
import Quickshell
import Quickshell.Io
import "ForestRuntimeParentController.js" as Parent

// One original Process. Mount independently of the conversation Loader.
// Explicit start only; no auto launch, restart, shell or native admission.
Item {
    id: root
    required property string privateDirectory
    property bool ready: false
    readonly property bool developmentChat: launchMode.development
    QtObject { id: launchMode; property bool development: false }
    // Child owner identity is not a journal/session admission reference.
    readonly property var runtimeIdentity: identityState.value
    QtObject { id: identityState; property var value: null }
    property bool reaped: false
    // Available only after verified exit AND original Process retirement.
    // Not a provider settlement or authorization for a successive turn.
    readonly property var retirementReceipt: reaped && outcome === "CLOSED" && controller
        ? controller.retirement() : null
    property string outcome: "NEW"
    property var controller: null
    property int originalPid: 0
    property bool started: false
    property bool retiring: false
    readonly property bool ending: shutdownState.requested
    QtObject { id: shutdownState; property bool requested: false }
    property bool exitSeen: false
    property bool killSent: false
    signal observed(var epoch, var result)
    signal submissionFinished(var epoch, var result)
    signal attachmentFinished(var epoch, var correlation, bool acknowledged)
    signal snapshotReceived(var epoch, var correlation, var snapshot)
    signal cancellationFinished(var epoch, var result)
    signal stopFinished(var epoch, var correlation, bool acknowledged)
    signal fault(var epoch, var correlation)
    signal finished()
    ElapsedTimer { id: lifetime }
    ElapsedTimer { id: cleanup }
    function currentProcess() {
        return started && !exitSeen && worker.running && worker.processId === originalPid && !retiring;
    }
    function retire() {
        if (retiring || exitSeen) return;
        retiring = true;
        outcome = "UNKNOWN_HOLD";
        ready = false;
        cleanup.restartMs();
        if (worker.running && (!started || worker.processId === originalPid)) worker.signal(15);
    }
    function start(protocol, development) {
        // Mount owner selects once. Existing callers select v1; explicit v2
        // remains a held control path. No settings/composer/wire override.
        const selected = protocol === undefined ? 1 : protocol;
        const dev = development === true;
        if ((selected !== 1 && selected !== 2) || (dev && selected !== 1)) return false;
        if (outcome !== "NEW" || worker.running || !privateDirectory.startsWith("/")) return false;
        launchMode.development = dev;
        outcome = "STARTING";
        lifetime.restartMs();
        controller = Parent.createController({
            monotonicNow: function() { return lifetime.elapsedMs(); },
            write: function(raw) {
                if (!root.currentProcess()) return false;
                worker.write(raw);
                return true;
            },
            retire: function() { root.retire(); }
        }, {
            identified: function(identity) {
                if (!root.currentProcess() || identityState.value !== null) {
                    root.controller.fail(); return;
                }
                identityState.value = identity;
                if (!root.ending) {
                    root.outcome = "RUNNING";
                    root.ready = true;
                }
            },
            observed: function(e,r) { root.observed(e,r); },
            submissionFinished: function(e,r) { root.submissionFinished(e,r); },
            attachmentFinished: function(e,c,r) { root.attachmentFinished(e,c,r); },
            snapshotReceived: function(e,c,s) { root.snapshotReceived(e,c,s); },
            cancellationFinished: function(e,r) { root.cancellationFinished(e,r); },
            stopFinished: function(e,c,r) { root.stopFinished(e,c,r); },
            fault: function(e,c) { root.fault(e,c); }
        }, selected, dev);
        worker.running = true;
        return true;
    }
    function observe(epoch) {
        if (!controller) return "REFUSED";
        const result = controller.observe(epoch);
        // A shared owner may retire before any SEND. Mirror the controller
        // END latch without reissuing or replacing the original operation.
        if (epoch === null && controller.state().ending && !exitSeen && !retiring) {
            shutdownState.requested = true;
            outcome = "ENDING";
            ready = false;
        }
        return result;
    }
    function submit(model,prompt,epoch) { return controller ? controller.submit(model,prompt,epoch) : "REFUSED"; }
    function attach(correlation) { return controller ? controller.attach(correlation) : false; }
    function cancelPending(epoch) { return controller ? controller.cancelPending(epoch) : "REFUSED"; }
    function stop(correlation) { return controller ? controller.stop(correlation) : false; }
    function withdraw(correlation) { return controller ? controller.withdraw(correlation) : false; }
    function end() {
        // Normal owner shutdown is distinct from a protocol/process fault.
        // Retain the exact child and deadline until original close and reap.
        if (!controller || outcome === "NEW") return false;
        if (exitSeen) return outcome === "CLOSED";
        if (retiring) return false;
        if (!controller.end()) return false;
        shutdownState.requested = true;
        outcome = "ENDING";
        ready = false;
        return true;
    }
    Process {
        id: worker
        running: false
        command: ["/usr/bin/python3","-I","-B","-u",
            Quickshell.shellPath("scripts/forest/real_local_runtime_stdio.py")]
            .concat(root.developmentChat ? ["--development-chat"] : [])
        workingDirectory: root.privateDirectory
        clearEnvironment: true
        environment: ({HOME:root.privateDirectory,TMPDIR:root.privateDirectory,LANG:"C.UTF-8"})
        stdinEnabled: true
        onStarted: {
            if (root.started || root.retiring || root.exitSeen || !processId
                    || lifetime.elapsedMs() >= 5000) {
                root.controller.fail(); return;
            }
            root.started = true;
            root.originalPid = processId;
            if (!root.controller.start(lifetime.elapsedMs())) {
                root.controller.fail(); return;
            }
        }
        stdout: SplitParser {
            splitMarker: ""
            onRead: function(data) {
                if (root.retiring) return;
                if (!root.currentProcess()) { root.controller.fail(); return; }
                root.controller.receive(data);
            }
        }
        stderr: SplitParser {
            splitMarker: ""
            onRead: function(data) {
                if (data.length && root.controller) root.controller.fail();
            }
        }
        onExited: function(code, exitStatus) {
            root.exitSeen = true;
            const ok = root.controller && root.controller.exit(code,exitStatus === 0);
            root.outcome = ok ? "CLOSED" : "UNKNOWN_HOLD";
            root.ready = false;
            settle.restart();
        }
    }
    Timer {
        interval: 25
        repeat: true
        running: root.outcome !== "NEW" && !root.exitSeen && !root.reaped
        onTriggered: {
            if (root.retiring) {
                if (cleanup.elapsedMs() >= 2000 && !root.killSent && worker.running
                        && (!root.started || worker.processId === root.originalPid)) {
                    root.killSent = true;
                    worker.signal(9);
                }
                if (cleanup.elapsedMs() >= 4000) {
                    root.outcome = "UNREAPED";
                    root.ready = false;
                    stop();
                    root.finished();
                }
            } else if (!root.started) {
                if (lifetime.elapsedMs() >= 5000) root.controller.fail();
            } else if (!root.currentProcess()) root.controller.fail();
            else root.controller.tick(lifetime.elapsedMs());
        }
    }
    Timer {
        id: settle
        interval: 100
        onTriggered: {
            root.reaped = root.exitSeen && !worker.running;
            if (!root.reaped) root.outcome = "UNREAPED";
            root.finished();
        }
    }
}
