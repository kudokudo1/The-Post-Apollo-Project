import QtQuick
import Quickshell
import Quickshell.Io

// Explicit startup overlay only. This file is not loaded in an ordinary boot.
//
// Reports measured load state to scripts/startup_overlay.py as idempotent
// snapshots: "configured" (first event-loop turn after construction) and one
// percent per rail. A rail's percent is four observed milestones, 25 each:
//   built      its active Loaders are Ready (partial while async ones load)
//   on output  the panel is assigned to the target output
//   mapped     its backing window is visible on that output
//   frame      a frame was swapped on that output after mapping
// A rail is F (failed) when one of its active Loaders reports Error.
// A snapshot that is not acknowledged is sent again later (with backoff).
// The witness stops once both rails are final or the overlay has gone.
Item {
    id: witness
    visible: false
    property var topPanel
    property var bottomPanel
    property var targetOutput
    property bool topPainted: false
    property bool bottomPainted: false
    property bool initialized: false
    property var milestones: []
    onMilestonesChanged: Qt.callLater(witness.pump)
    property bool stopped: false
    property string delivered: ""
    property var inFlight: []
    property int retries: 0
    property double retryAt: 0
    readonly property var topWindow: topPanel ? topPanel.contentItem.Window.window : null
    readonly property var bottomWindow: bottomPanel ? bottomPanel.contentItem.Window.window : null
    readonly property bool topEligible: !!targetOutput && !!topWindow
        && topPanel.screen === targetOutput && topPanel.backingWindowVisible
    readonly property bool bottomEligible: !!targetOutput && !!bottomWindow
        && bottomPanel.screen === targetOutput && bottomPanel.backingWindowVisible
    onTopWindowChanged: { if (!stopped) topPainted = false; requestCatchUp() }
    onBottomWindowChanged: { if (!stopped) bottomPainted = false; requestCatchUp() }
    onTopEligibleChanged: { if (!topEligible && !stopped) topPainted = false; requestCatchUp() }
    onBottomEligibleChanged: { if (!bottomEligible && !stopped) bottomPainted = false; requestCatchUp() }
    onTargetOutputChanged: {
        if (stopped)
            return;
        topPainted = false;
        bottomPainted = false;
        requestCatchUp();
    }
    onTopPaintedChanged: Qt.callLater(witness.pump)
    onBottomPaintedChanged: Qt.callLater(witness.pump)

    function requestCatchUp() {
        if (!stopped)
            Qt.callLater(witness.repaintEligible);
    }
    function repaintEligible() {
        // A static surface might have submitted its only frame before the
        // target output/window became eligible. Request a real new frame;
        // only onFrameSwapped can record evidence.
        if (topEligible && !topPainted)
            topWindow.update();
        if (bottomEligible && !bottomPainted)
            bottomWindow.update();
    }

    // Loaders are recognized by their own property set; Loader items are
    // parented to the Loader, so the walk also covers loaded content.
    function census(item, tally) {
        if (!item)
            return tally;
        if (item.asynchronous !== undefined && item.sourceComponent !== undefined
                && item.status !== undefined && item.active && item.status !== Loader.Null) {
            tally.total++;
            if (item.status === Loader.Ready)
                tally.ready++;
            else if (item.status === Loader.Error)
                tally.failed++;
        }
        const kids = item.children;
        for (let i = 0; i < kids.length; ++i)
            census(kids[i], tally);
        return tally;
    }
    function railPercent(panel, eligible, painted) {
        if (!panel)
            return "0";
        const loaders = census(panel.contentItem, { total: 0, ready: 0, failed: 0 });
        if (loaders.failed > 0)
            return "F";
        let percent = loaders.total > 0 ? Math.floor(25 * loaders.ready / loaders.total) : 25;
        if (!!targetOutput && panel.screen === targetOutput)
            percent += 25;
        if (eligible)
            percent += 25;
        if (eligible && painted)
            percent += 25;
        return String(percent);
    }
    function snapshot() {
        const state = [initialized ? "1" : "0",
                railPercent(topPanel, topEligible, topPainted),
                railPercent(bottomPanel, bottomEligible, bottomPainted)];
        if (milestones.length)
            state.push("m=" + milestones.map(row => row.id + ":" + row.elapsedMs).join(","));
        return state;
    }
    function terminalState(state) {
        return state[0] === "1" && (state[1] === "100" || state[1] === "F")
            && (state[2] === "100" || state[2] === "F");
    }
    function pump() {
        if (stopped || !initialized || handoff.running || Date.now() < retryAt)
            return;
        const state = snapshot();
        if (state.join(" ") === delivered)
            return;
        inFlight = state;
        handoff.command = ["/usr/bin/python3", Quickshell.env("POST_APOLLO_STARTUP_HELPER"),
                           "--state"].concat(state);
        handoff.running = true;
    }

    Component.onCompleted: Qt.callLater(function () {
        // Observe the first ordinary event-loop turn after construction;
        // this does not stand in for a visible or interactive desktop.
        witness.initialized = true;
        witness.requestCatchUp();
        witness.pump();
    })

    // Async Loaders and output/mapping changes have no single signal here;
    // re-measure on a short cadence until both rails are final.
    Timer {
        interval: 250
        repeat: true
        running: witness.initialized && !witness.stopped
        onTriggered: witness.pump()
    }

    Connections {
        target: witness.topEligible && !witness.topPainted ? witness.topWindow : null
        function onFrameSwapped() {
            if (witness.topEligible)
                witness.topPainted = true;
        }
    }
    Connections {
        target: witness.bottomEligible && !witness.bottomPainted ? witness.bottomWindow : null
        function onFrameSwapped() {
            if (witness.bottomEligible)
                witness.bottomPainted = true;
        }
    }
    Process {
        id: handoff
        onExited: function(exitCode, exitStatus) {
            if (exitStatus === 0 && exitCode === 0) {
                witness.delivered = witness.inFlight.join(" ");
                witness.retries = 0;
                if (witness.terminalState(witness.inFlight))
                    witness.stopped = true;
            } else if (exitStatus === 0 && exitCode === 1) {
                // Not acknowledged in time (a busy desktop): keep the state
                // and send it again; a lost receipt must not freeze the bar.
                witness.retries++;
                witness.retryAt = Date.now() + Math.min(4000, 250 * Math.pow(2, witness.retries));
                console.warn("Startup witness: snapshot not acknowledged, retry", witness.retries);
            } else {
                // The overlay was closed (or the helper is unusable).
                witness.stopped = true;
            }
            Qt.callLater(witness.pump);
        }
    }
}
