import QtQuick
import Quickshell

ShellRoot {
    id: witness
    property bool sawHeld: false
    property bool failed: false
    property int scenario: 0
    property int observedCount: 0
    property bool sawCancel: false
    property bool sawUnknown: false
    function fail(reason) {
        if (failed) return;
        failed = true;
        console.error("CHERRY_RUNTIME_PROCESS_FAIL " + reason);
        if (host.controller && !host.exitSeen) host.end();
        else Qt.quit();
    }
    ForestRuntimeProcess {
        id: host
        privateDirectory: Quickshell.shellPath("private")
        onReadyChanged: {
            if (ready && !failed && (!runtimeIdentity
                    || runtimeIdentity.protocol !== 1
                    || !/^[0-9a-f]{32}$/.test(runtimeIdentity.ownerId)
                    || runtimeIdentity.sessionId !== null
                    || runtimeIdentity.admission !== "HOLD"
                    || runtimeIdentity.nextTurnAllowed !== false
                    || observe(1) !== "PENDING"))
                witness.fail("identity or observe queue");
        }
        onObserved: function(epoch,result) {
            if (epoch !== 1 || result !== true || ++witness.observedCount !== 1
                    || submit("granite3.3:2b","Reply with READY.",epoch) !== "PENDING")
                witness.fail("observe or submit");
        }
        onSubmissionFinished: function(epoch,result) {
            if (epoch !== 1 || result !== "HELD" || witness.sawHeld)
                witness.fail("not held");
            else witness.sawHeld = true;
        }
        onAttachmentFinished: witness.fail("unexpected attachment")
        onSnapshotReceived: witness.fail("unexpected snapshot")
        onCancellationFinished: witness.fail("unexpected cancel")
        onStopFinished: witness.fail("unexpected stop")
        onFault: witness.fail("fault")
        onFinished: {
            if (!witness.failed && witness.sawHeld && witness.observedCount === 1
                    && reaped && !ready && outcome === "CLOSED"
                    && controller.state().phase === "REAPED"
                    && retirementReceipt !== null && retirementReceipt.epoch === 1
                    && retirementReceipt.ownerId === runtimeIdentity.ownerId
                    && retirementReceipt.correlation === null
                    && retirementReceipt.submission === "HELD"
                    && retirementReceipt.closeOutcome === "UNKNOWN_HOLD"
                    && retirementReceipt.nextTurnAllowed === false && !start()) {
                // Second independent lifetime begins only after the first is
                // verified reaped; this is not an automatic product restart.
                if (!idleHost.start()) witness.fail("idle start");
            } else {
                if (!witness.failed) witness.fail("exit evidence");
                Qt.quit();
            }
        }
    }
    ForestRuntimeProcess {
        id: idleHost
        privateDirectory: Quickshell.shellPath("private")
        onReadyChanged: {
            if (ready && !witness.failed) {
                if (!runtimeIdentity || runtimeIdentity.ownerId === host.runtimeIdentity.ownerId
                        || !end() || ready || !ending || !end()
                        || observe(1) !== "REFUSED")
                    witness.fail("idle end");
            }
        }
        onFault: witness.fail("idle end fault")
        onSubmissionFinished: witness.fail("idle submission")
        onFinished: {
            if (!witness.failed && reaped && !ready && outcome === "CLOSED"
                    && retirementReceipt !== null
                    && retirementReceipt.ownerId === runtimeIdentity.ownerId
                    && retirementReceipt.epoch === null
                    && retirementReceipt.submission === null
                    && retirementReceipt.correlation === null
                    && retirementReceipt.closeOutcome === "UNKNOWN_HOLD"
                    && retirementReceipt.nextTurnAllowed === false && !start()) {
                console.info("CHERRY_RUNTIME_PROCESS_PASS held actual child and idle END reaped");
            } else if (!witness.failed) witness.fail("idle end evidence");
            Qt.quit();
        }
    }
    Timer { interval: 12000; running:true; onTriggered: { witness.fail("deadline"); Qt.quit(); } }
    Component.onCompleted: Qt.callLater(function() {
        if (!host.start()) witness.fail("start");
    })
}
