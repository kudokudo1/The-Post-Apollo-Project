import QtQuick
import Quickshell

// Passive generation-local timing; it never opens, closes, or retires a
// window, and it never claims data or resource readiness from a frame.
Scope {
    id: timing
    required property string widgetId
    required property bool opened
    property var panel: null
    property bool contentReady: true
    property bool initialized: false
    property double requestedAt: 0
    property bool frameReported: false
    readonly property var renderWindow: panel?.contentItem?.Window.window ?? null
    readonly property bool frameEligible: initialized && opened && !frameReported
        && !!renderWindow && panel.backingWindowVisible && contentReady
    function note(stage) {
        console.info("WIDGET_LIFECYCLE // " + widgetId + " // " + stage
            + " // ms=" + Math.max(0, Date.now() - requestedAt));
    }
    function begin() {
        requestedAt = Date.now();
        frameReported = false;
        note(panel ? "open-warm" : "open-cold");
        Qt.callLater(requestFrame);
    }
    function requestFrame() { if (frameEligible) renderWindow.update(); }
    Component.onCompleted: {
        initialized = true;
        if (opened) begin();
    }
    onOpenedChanged: if (initialized) {
        if (opened) begin();
        else {
            note(panel ? "closed-mounted" : "closed-unmounted");
            frameReported = true;
        }
    }
    onPanelChanged: if (initialized && opened && panel) note("mounted");
    onFrameEligibleChanged: if (frameEligible) Qt.callLater(requestFrame)
    Connections {
        target: timing.frameEligible ? timing.renderWindow : null
        function onFrameSwapped() {
            if (!timing.frameEligible) return;
            timing.note("first-content-frame");
            timing.frameReported = true;
        }
    }
}
