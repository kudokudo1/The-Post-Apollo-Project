import QtQuick
import Quickshell
import Quickshell.Io

// Explicit startup overlay only. This file is not loaded in an ordinary boot.
Item {
    id: witness
    visible: false
    property var topPanel
    property var bottomPanel
    property var targetOutput
    property bool topPainted: false
    property bool bottomPainted: false
    property bool initialized: false
    property bool failed: false
    property int acknowledged: 0
    property string firstSurface: ""
    readonly property var stageArgs: ["--configured",
        firstSurface === "dock" ? "--dock-frame" : "--top-frame", "--ready"]
    readonly property var topWindow: topPanel ? topPanel.contentItem.Window.window : null
    readonly property var bottomWindow: bottomPanel ? bottomPanel.contentItem.Window.window : null
    readonly property bool topEligible: !!targetOutput && !!topWindow
        && topPanel.screen === targetOutput && topPanel.backingWindowVisible
    readonly property bool bottomEligible: !!targetOutput && !!bottomWindow
        && bottomPanel.screen === targetOutput && bottomPanel.backingWindowVisible
    onTopWindowChanged: { if (acknowledged < 3) topPainted = false; requestCatchUp() }
    onBottomWindowChanged: { if (acknowledged < 3) bottomPainted = false; requestCatchUp() }
    onTopEligibleChanged: { if (!topEligible && acknowledged < 3) topPainted = false; requestCatchUp() }
    onBottomEligibleChanged: { if (!bottomEligible && acknowledged < 3) bottomPainted = false; requestCatchUp() }
    function requestCatchUp() {
        if (acknowledged < 3)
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
    function recordSurface(name) {
        if (!firstSurface)
            firstSurface = name;
        if (name === "top")
            topPainted = true;
        else
            bottomPainted = true;
    }
    Component.onCompleted: Qt.callLater(function () {
        // Observe the first ordinary event-loop turn after construction;
        // this does not stand in for a visible or interactive desktop.
        witness.initialized = true;
        witness.sendNext();
        witness.requestCatchUp();
    })
    onTargetOutputChanged: if (acknowledged < stageArgs.length) {
        topPainted = false;
        bottomPainted = false;
        if (acknowledged < 2 && !handoff.running)
            firstSurface = "";
        requestCatchUp();
    }
    readonly property bool bothPainted: topPainted && bottomPainted
    readonly property bool onePainted: topPainted || bottomPainted
    onOnePaintedChanged: sendNext()
    onBothPaintedChanged: sendNext()

    function sendNext() {
        if (!initialized || failed || handoff.running || acknowledged >= stageArgs.length
                || (acknowledged === 1 && !onePainted)
                || (acknowledged === 2 && !bothPainted))
            return;
        handoff.running = true;
    }

    Connections {
        target: witness.topEligible && !witness.topPainted ? witness.topWindow : null
        function onFrameSwapped() {
            if (witness.topEligible)
                witness.recordSurface("top");
        }
    }
    Connections {
        target: witness.bottomEligible && !witness.bottomPainted ? witness.bottomWindow : null
        function onFrameSwapped() {
            if (witness.bottomEligible)
                witness.recordSurface("dock");
        }
    }
    Process {
        id: handoff
        command: ["/usr/bin/python3", Quickshell.env("POST_APOLLO_STARTUP_HELPER"),
                  witness.stageArgs[witness.acknowledged] || ""]
        onExited: function(exitCode, exitStatus) {
            if (exitCode !== 0 || exitStatus !== 0) {
                witness.failed = true;
                return;
            }
            ++witness.acknowledged;
            Qt.callLater(witness.sendNext);
        }
    }
}
