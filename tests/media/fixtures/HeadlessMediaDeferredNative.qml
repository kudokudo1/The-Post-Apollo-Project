import QtQuick
import Quickshell
import "services/media"

ShellRoot {
    id: test
    readonly property string trial: Quickshell.env("PA_DEFERRED_TEST")
    property int phase: 0
    property int ticks: 0
    property int loadCount: 0
    property bool checkedActive: false
    property var acknowledged: null
    readonly property var station: ({source: "radio-browser", kind: "station", id: "station-A"})
    function check(ok, label) {
        if (!ok) {
            console.error("DEFERRED_NATIVE_FAIL", trial, label, bridge.message, bridge.deferredMessage);
            Qt.exit(1);
        }
        return ok;
    }

    HeadlessMediaController {
        id: bridge
        intentContext: test.trial === "legacy" ? "" : "radio/A/open"
        intentSelectionContext: "station-A"
        ownedHifiRoute: ["stage","stage-peer"].includes(test.trial)
        requireOwnedPeer: ownedHifiRoute
        ownedHifiPeer: ownedHifiRoute ? "1000:800" : ""
        onLoadFinished: ref => { test.loadCount++; test.acknowledged=ref; }
    }

    Timer {
        interval: 8
        repeat: true
        running: true
        onTriggered: {
            if (++test.ticks >= 400) {
                test.check(false, "timeout phase " + test.phase);
                return;
            }
            if (test.phase === 0) {
                if (bridge.activeRequest || !bridge.snapshot) return;
                if (!test.check(bridge.ownerStamp(bridge.snapshot).generation === 7, "initial evidence")) return;
                bridge.refresh();
                if (!test.check(bridge.activeRequest?.action === "snapshot" && !bridge.busy, "read-only process in flight")) return;
                if (test.trial === "legacy") {
                    if (!test.check(!bridge.selectMedia(test.station), "legacy Weather does not defer")) return;
                } else if (test.trial === "select") {
                    if (!test.check(bridge.selectMedia(test.station)
                        && bridge.deferredAction === "select" && !bridge.loadMedia(test.station)
                        && !bridge.transport("play"), "single queued SELECT wins")) return;
                } else if (test.trial === "play" || test.trial.startsWith("stage") || test.trial === "stale-play") {
                    if (!test.check(bridge.transport("play") && bridge.deferredAction === "play",
                                    "pinned PLAY accepted pending")) return;
                    if (test.trial === "stage-peer") bridge.ownedHifiPeer = "1001:801";
                } else if (test.trial === "shared-stage") {
                    if (!test.check(!bridge.transport("play"), "no staged target on shared controller")) return;
                } else {
                    if (!test.check(bridge.loadMedia(test.station) && bridge.deferredAction === "load",
                                    "pinned LOAD accepted pending")) return;
                    if (test.trial === "load" && !test.check(!bridge.transport("play"), "no queued autoplay")) return;
                    if (test.trial === "selection") { bridge.intentSelectionContext = "station-B"; bridge.intentSelectionContext = "station-A"; }
                    if (test.trial === "switch") { bridge.intentContext = "radio/B/open"; bridge.intentContext = "radio/A/open"; }
                    if (test.trial === "close") bridge.intentContext = "";
                    if (test.trial === "route") { bridge.routeReady = false; bridge.routeReady = true; }
                    if (test.trial === "stop" && !test.check(!bridge.transport("stop"), "cancel only, not speculative STOP")) return;
                }
                test.phase=1;
                return;
            }
            if (bridge.activeRequest?.action === "load" && test.trial === "active-load" && !test.checkedActive) {
                test.checkedActive = true;
                if (!test.check(!bridge.selectMedia(test.station) && !bridge.transport("play")
                    && !bridge.transport("stop") && !bridge.deferredAction, "actual LOAD not preempted")) return;
            }
            if (bridge.activeRequest || bridge.queuedIntent) return;
            if (test.trial === "select" && !test.check(bridge.selection?.id === "station-A" && !test.loadCount, "SELECT delivered once")) return;
            if (["load","active-load"].includes(test.trial)
                && !test.check(test.loadCount === 1 && test.acknowledged?.id === "station-A"
                      && (test.trial !== "active-load" || test.checkedActive), "LOAD delivered once")) return;
            if (["stale","switch","selection","close","route","stop","bad","receiver-refused"].includes(test.trial)
                && !test.check(test.loadCount === 1 && !test.acknowledged && bridge.deferredMessage.length > 0,
                               "single null LOAD completion and outcome")) return;
            if (["play","stage"].includes(test.trial)
                && !test.check(bridge.message === "PLAY / COMMAND ACCEPTED", "PLAY receipt")) return;
            if (test.trial === "stale-play"
                && !test.check(bridge.deferredMessage.includes("STATUS CHANGED"), "changed queue refused")) return;
            console.error("DEFERRED_NATIVE_PASS", test.trial);
            Qt.quit();
        }
    }

    Component.onCompleted: bridge.refresh()
}
