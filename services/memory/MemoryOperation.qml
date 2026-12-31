pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services.time

// A transient operation request, not a saved privilege or a password store.
// Shared native Polkit agent is owned by the existing shell loader.
Scope {
    id: owner
    property bool busy: false
    property bool waiting: false
    property string kind: ""
    property int requestedGiB: 0
    property string feedback: "NO NATIVE REQUEST"
    property bool gotOutput: false
    property bool gotExit: false
    property bool exitOk: false
    property string output: ""
    property int revision: 0
    readonly property string helperPath: "/usr/local/sbin/post-apollo-memory-add-swap"

    function request(action, size) {
        if (busy || TimeSettings.externalSystemAuthBusy || TimeSettings.authSessionActive || TimeSettings.resyncAuthPending
                || TimeSettings.timezoneAuthPending) {
            feedback = "AN AUTHORIZATION REQUEST IS ALREADY ACTIVE";
            return;
        }
        if (action !== "verify" && action !== "persist" && ((action !== "add" && action !== "expand") || !Number.isInteger(size)
                || size < 4 || size > 64 || size % 4 !== 0))
            return;
        kind = action;
        requestedGiB = action === "add" || action === "expand" ? size : 0;
        gotOutput = false;
        gotExit = false;
        exitOk = false;
        output = "";
        TimeSettings.externalSystemAuthBusy = true;
        busy = true;
        waiting = true;
        if (waiting) feedback = "WAITING FOR SYSTEM AUTHORIZATION AGENT";
        if (waiting) agentTimeout.restart();
    }
    function agentReady() {
        if (!busy || !waiting || operation.running) return;
        if (TimeSettings.authSessionActive || TimeSettings.resyncAuthPending
                || TimeSettings.timezoneAuthPending) {
            cancelWaiting("CLOCK AUTHORIZATION ACTIVE // TRY AGAIN");
            return;
        }
        agentTimeout.stop();
        waiting = false;
        feedback = "AUTHENTICATE // WAIT FOR SYSTEM RESULT";
        const args = ["/usr/bin/pkexec", "--disable-internal-agent", helperPath];
        if (kind === "add") args.push("add-authorized", String(requestedGiB));
        else if (kind === "expand") args.push("expand-authorized", String(requestedGiB));
        else if (kind === "persist") args.push("persist-authorized");
        else args.push("verify-authorized");
        operation.exec(args);
    }
    function cancelWaiting(message) {
        if (!waiting) return;
        agentTimeout.stop();
        waiting = false;
        busy = false;
        TimeSettings.externalSystemAuthBusy = false;
        feedback = message;
    }
    function finish() {
        if (!gotOutput || !gotExit) return;
        let verified = false;
        try {
            const line = output.trim().split("\n").pop();
            if (kind === "expand") {
                const result = JSON.parse(line.replace(/^VERIFIED EXPANSION: /, ""));
                verified = line.indexOf("VERIFIED EXPANSION: ") === 0
                    && Number.isSafeInteger(result.sizeKiB)
                    && result.sizeKiB <= requestedGiB * 1048576
                    && result.sizeKiB >= requestedGiB * 1048576 - 2048
                    && result.basePriority === 10 && result.extensionPriority === 9
                    && result.temporary === true;
            } else if (kind === "persist") {
                const result = JSON.parse(line.replace(/^VERIFIED PERSISTENCE: /, ""));
                verified = line.indexOf("VERIFIED PERSISTENCE: ") === 0 && result.enabled === true;
            } else {
            const result = JSON.parse(line.replace(/^VERIFIED ACTIVE: /, ""));
            verified = line.indexOf("VERIFIED ACTIVE: ") === 0
                && Number.isSafeInteger(result.sizeKiB) && result.sizeKiB > 0
                && result.priority === 10
                && (kind !== "add" || (result.sizeKiB <= requestedGiB * 1048576
                    && result.sizeKiB >= requestedGiB * 1048576 - 1024));
            }
        } catch (e) {}
        feedback = exitOk && verified
            ? (kind === "persist" ? "BOOT ENABLEMENT VERIFIED // REBOOT TEST PENDING"
                : kind === "expand" ? "EXPANSION VERIFIED // TEMPORARY UNTIL REBOOT"
                : "VERIFIED ACTIVE // REFRESHING KERNEL SWAP")
            : "NOT VERIFIED // CHECK HOST AND KERNEL SWAP; NO AUTO RETRY";
        busy = false;
        TimeSettings.externalSystemAuthBusy = false;
        revision++;
    }
    Timer {
        id: agentTimeout
        interval: 6000
        repeat: false
        onTriggered: owner.cancelWaiting("NATIVE AUTHORIZATION AGENT UNAVAILABLE")
    }
    Process {
        id: operation
        stdout: StdioCollector {
            onStreamFinished: {
                owner.output = this.text.slice(-4096);
                owner.gotOutput = true;
                owner.finish();
            }
        }
        onExited: function(code, exitStatus) {
            owner.exitOk = code === 0 && exitStatus === 0;
            owner.gotExit = true;
            owner.finish();
        }
    }
}
