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
        function onFrameSwapped() { if (coordinator.topEligible) coordinator.topPainted = true; }
    }
    Connections {
        target: coordinator.bottomEligible && !coordinator.bottomPainted ? coordinator.bottomWindow : null
        function onFrameSwapped() { if (coordinator.bottomEligible) coordinator.bottomPainted = true; }
    }
    Component.onCompleted: Qt.callLater(function() {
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
