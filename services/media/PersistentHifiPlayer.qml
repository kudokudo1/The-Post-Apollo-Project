import QtQuick
import Quickshell
import Quickshell.Io
import "HifiSetupPolicy.js" as OutputPolicy

Scope {
    id: player
    required property string role
    property bool observing: false
    property var output: null
    property string musicFolder: ""
    property string peer: ""
    property string audioEpoch: ""
    property bool speakerAuxReady: false
    readonly property bool canStartSpeakerAux: canStartDeckOut && !!OutputPolicy.outputTuple(output)
    function startSpeakerAux() {
        if (!canStartSpeakerAux) return false;
        const target = OutputPolicy.outputTuple(output);
        worker.restartOperation = false;
        worker.ensureOperation = true;
        worker.exec(["/usr/bin/python3", "-B", Quickshell.shellPath("scripts/media/hifi_persistent_player.py"),
            "ensure", "library", "--speaker-aux", "--sink", target.name, "--serial", String(target.serial),
            "--folder", musicFolder]);
        return true;
    }
    property string message: ""
    property string state: "idle"
    readonly property bool restarting: worker.running && worker.restartOperation
    readonly property bool ready: observing && !restarting && state === "ready" && peer !== ""
    property string recoveryNotice: ""
    property string librarySpeakerPeer: ""
    signal librarySpeakerStartResolved(bool ready, string detail)
    readonly property bool librarySpeakerReady: role === "library" && ready && librarySpeakerPeer === peer
    property string radioDeckOutPeer: ""
    readonly property bool radioDeckOutReady: role === "radio" && ready && radioDeckOutPeer === peer
    readonly property bool canStartRadioDeckOut: role === "radio" && observing && state === "idle" && !worker.running
    function startRadioDeckOut() {
        if (!canStartRadioDeckOut) return false;
        worker.restartOperation = false;
        worker.ensureOperation = true;
        worker.radioDeckOutOperation = true;
        worker.exec(["/usr/bin/python3", "-B",
            Quickshell.shellPath("scripts/media/hifi_persistent_player.py"),
            "ensure", "radio", "--px6-deck-out"]);
        return true;
    }
    readonly property bool canRestartRadio: role === "radio" && ready && !worker.running
    function restartRadio(expectedPeer) {
        if (!canRestartRadio || expectedPeer !== peer) return false;
        recoveryNotice = "";
        worker.radioDeckOutOperation = false;
        worker.restartOperation = true;
        worker.ensureOperation = true;
        worker.exec(["/usr/bin/python3", "-B",
            Quickshell.shellPath("scripts/media/hifi_persistent_player.py"),
            "restart", "radio", "--expected-peer", expectedPeer]);
        return true;
    }
    readonly property bool starting: worker.running && worker.ensureOperation
    readonly property bool canStart: observing && state !== "existing-unverified"
        && (role === "optical" ? state === "idle" && !worker.running
                              : !!OutputPolicy.outputTuple(output) && (role === "radio" || !!musicFolder))
    readonly property bool canStartDeckOut: role === "library" && observing && state === "idle"
        && !worker.running && !!musicFolder
    function startDeckOut(librarySpeaker = false) {
        if (!canStartDeckOut) return false;
        worker.librarySpeakerOperation = librarySpeaker;
        worker.radioDeckOutOperation = false;
        worker.restartOperation = false;
        worker.ensureOperation = true;
        worker.exec(["/usr/bin/python3", "-B",
            Quickshell.shellPath("scripts/media/hifi_persistent_player.py"),
            "ensure", "library", librarySpeaker ? "--px6-lib" : "--deck-out", "--folder", musicFolder]);
        return true;
    }
    function run(ensure) {
        if (!observing || worker.running || (ensure && !canStart)) return false;
        const args = ["/usr/bin/python3", "-B",
            Quickshell.shellPath("scripts/media/hifi_persistent_player.py"),
            ensure ? "ensure" : "probe", role];
        if (ensure && role === "optical") {
            if (musicFolder) args.push("--folder", musicFolder);
            args.push("--recorder-take-root", Quickshell.dataDir + "/hi-fi-takes");
        } else if (ensure) {
            const target = OutputPolicy.outputTuple(output);
            args.push("--sink",target.name,"--serial",String(target.serial));
            if (role === "library") args.push("--folder",musicFolder);
        }
        worker.restartOperation = false;
        worker.radioDeckOutOperation = false;
        worker.librarySpeakerOperation = false;
        worker.ensureOperation = ensure;
        worker.exec(args);
        return true;
    }
    onObservingChanged: if (!observing) { peer = ""; audioEpoch = ""; speakerAuxReady = false; librarySpeakerPeer = ""; state = "idle"; }
    Timer {
        interval: 1800
        repeat: true
        triggeredOnStart: true
        running: player.observing
        onTriggered: player.run(false)
    }
    Timer {
        id: recoveryNoticeTimer
        interval: 5200
        onTriggered: player.recoveryNotice = ""
    }
    Process {
        id: worker
        property bool ensureOperation: false
        property bool radioDeckOutOperation: false
        property bool librarySpeakerOperation: false
        property bool restartOperation: false
        stdout: StdioCollector { id: reply }
        onExited: (exitCode, exitStatus) => {
            if (!player.observing) return;
            let data = null;
            try { if (exitCode === 0 && exitStatus === 0) data = JSON.parse(reply.text); } catch (_) {}
            const peer = String(data?.peer || "");
            player.peer = data?.state === "ready" && /^[0-9]+:[0-9]+$/.test(peer) ? peer : "";
            player.audioEpoch = player.peer && /^[a-f0-9]{32}$/.test(data?.audioEpoch || "") ? data.audioEpoch : "";
            player.speakerAuxReady = player.role === "library" && !!player.peer && data?.speakerAux === true;
            player.librarySpeakerPeer = player.role === "library" && data?.librarySpeaker === true ? player.peer : "";
            if (radioDeckOutOperation && player.peer) player.radioDeckOutPeer = player.peer;
            else if (player.peer !== player.radioDeckOutPeer) player.radioDeckOutPeer = "";
            player.state = player.peer ? "ready" : data?.state === "ready" ? "unavailable" : (data?.state || "unavailable");
            player.message = String(data?.message || "Dedicated player could not be verified");
            if (librarySpeakerOperation) {
                librarySpeakerOperation = false;
                player.librarySpeakerStartResolved(player.librarySpeakerReady, player.message);
            }
            if (restartOperation) {
                player.recoveryNotice = player.message;
                recoveryNoticeTimer.restart();
            }
        }
    }
}
