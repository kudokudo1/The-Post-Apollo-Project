import QtQuick
import Quickshell

// Shared boot boundary. Only cheap preparation jobs belong here; no widget
// activation, network discovery, or native window construction by default.
Scope {
    id: coordinator
    required property var topPanel
    required property var bottomPanel
    required property var targetOutput
    property var prepareJobs: []
    property var desiredOutput: targetOutput
    // First observed QML checkpoint is the monotonic origin. Completion
    // callbacks may run after other construction; these are NOT build durations.
    property var milestones: []
    property bool milestoneClockStarted: false
    readonly property var milestoneIds: [
        "appcontrol-host", "media", "camera", "hospital", "finance-host", "git-host",
        "company-network", "tasks", "forest", "apollo-hub", "network", "cpuplus",
        "weather", "volume", "social", "time", "notifications", "trash", "tomograph",
        "projector", "creation-station", "music-creation-station", "soul", "cherry", "credenza", "power",
        "shell-completed", "event-loop", "top-assigned", "top-mapped", "top-frame",
        "dock-assigned", "dock-mapped", "dock-frame", "rails-ready", "finance-prewarm", "git-prewarm"
    ]
    ElapsedTimer { id: milestoneClock }
    function record(id) {
        if (railsReported || !milestoneClock || !Array.isArray(milestoneIds) || !Array.isArray(milestones)
                || milestoneIds.indexOf(id) < 0 || milestones.some(row => row.id === id)) return;
        let ms = 0;
        if (!milestoneClockStarted) {
            milestoneClock.restartMs();
            milestoneClockStarted = true;
        } else ms = Math.round(milestoneClock.elapsedMs());
        if (ms < 0 || ms > 600000) return;
        milestones = milestones.concat([{id: id, elapsedMs: ms}]);
        console.info("STARTUP_MILESTONE // " + id + " // from-first-ms=" + ms);
    }
    readonly property bool topAssigned: !!desiredOutput && topPanel?.screen === desiredOutput
    readonly property bool dockAssigned: !!desiredOutput && bottomPanel?.screen === desiredOutput
    readonly property bool topMapped: topAssigned && !!topPanel?.backingWindowVisible
    readonly property bool dockMapped: dockAssigned && !!bottomPanel?.backingWindowVisible
    onTopAssignedChanged: if (topAssigned) record("top-assigned")
    onDockAssignedChanged: if (dockAssigned) record("dock-assigned")
    onTopMappedChanged: if (topMapped) record("top-mapped")
    onDockMappedChanged: if (dockMapped) record("dock-mapped")
    property bool initialized: false
    property bool released: false
    property bool railsReported: false
    property bool topPainted: false
    property bool bottomPainted: false
    readonly property double startedAt: Date.now()
    readonly property var topWindow: topPanel?.contentItem?.Window.window ?? null
    readonly property var bottomWindow: bottomPanel?.contentItem?.Window.window ?? null
    readonly property bool topEligible: !released && targetOutput && topWindow
        && topPanel.screen === targetOutput && topPanel.backingWindowVisible
    readonly property bool bottomEligible: !released && targetOutput && bottomWindow
        && bottomPanel.screen === targetOutput && bottomPanel.backingWindowVisible
    readonly property bool ready: initialized && topEligible && bottomEligible && topPainted && bottomPainted
    onReadyChanged: if (ready && !railsReported) {
        record("rails-ready");
        railsReported = true;
        console.info("WIDGET_LIFECYCLE // shell // rails-rendered // ms=" + (Date.now() - startedAt));
    }
    function requestFrames() {
        if (released) return;
        if (topEligible && !topPainted) topWindow.update();
        if (bottomEligible && !bottomPainted) bottomWindow.update();
    }
    onTargetOutputChanged: if (!released) {
        topPainted = false; bottomPainted = false;
        Qt.callLater(requestFrames);
    }
    onTopWindowChanged: if (!released) { topPainted = false; Qt.callLater(requestFrames); }
    onBottomWindowChanged: if (!released) { bottomPainted = false; Qt.callLater(requestFrames); }
    onTopEligibleChanged: if (!released) { if (!topEligible) topPainted = false; Qt.callLater(requestFrames); }
    onBottomEligibleChanged: if (!released) { if (!bottomEligible) bottomPainted = false; Qt.callLater(requestFrames); }
    Connections {
        target: coordinator.topEligible && !coordinator.topPainted ? coordinator.topWindow : null
        function onFrameSwapped() { if (coordinator.topEligible) { coordinator.record("top-frame"); coordinator.topPainted = true; } }
    }
    Connections {
        target: coordinator.bottomEligible && !coordinator.bottomPainted ? coordinator.bottomWindow : null
        function onFrameSwapped() { if (coordinator.bottomEligible) { coordinator.record("dock-frame"); coordinator.bottomPainted = true; } }
    }
    Component.onCompleted: Qt.callLater(function() {
        coordinator.record("event-loop");
        if (coordinator.topAssigned) coordinator.record("top-assigned");
        if (coordinator.topMapped) coordinator.record("top-mapped");
        if (coordinator.dockAssigned) coordinator.record("dock-assigned");
        if (coordinator.dockMapped) coordinator.record("dock-mapped");
        coordinator.initialized = true;
        console.info("WIDGET_LIFECYCLE // shell // event-loop // ms=" + (Date.now() - coordinator.startedAt));
        coordinator.requestFrames();
    })
    property int nextJob: 0
    Timer {
        interval: 120
        repeat: true
        running: coordinator.ready && !coordinator.released
        onTriggered: {
            if (!coordinator.ready) return;
            if (coordinator.nextJob < coordinator.prepareJobs.length) {
                const job = coordinator.prepareJobs[coordinator.nextJob++];
                try { job(); } catch (error) { console.warn("WIDGET_STARTUP_PREPARE_FAILED // " + error); }
            }
            if (coordinator.nextJob >= coordinator.prepareJobs.length) coordinator.released = true;
        }
    }
}
