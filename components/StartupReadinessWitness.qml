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
    readonly property var stageArgs: ["--configured", "--first-frame", "--ready"]
    Component.onCompleted: Qt.callLater(function () {
        // Observe the first ordinary event-loop turn after construction;
        // this does not stand in for a visible or interactive desktop.
        witness.initialized = true;
        witness.sendNext();
    })
    onTargetOutputChanged: if (acknowledged < stageArgs.length) {
        topPainted = false;
        bottomPainted = false;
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
        target: witness.topPanel && !witness.topPainted ? witness.topPanel.contentItem.Window.window : null
        function onFrameSwapped() {
            if (witness.targetOutput && witness.topPanel.screen === witness.targetOutput
                    && witness.topPanel.backingWindowVisible)
                witness.topPainted = true;
        }
    }
    Connections {
        target: witness.bottomPanel && !witness.bottomPainted ? witness.bottomPanel.contentItem.Window.window : null
        function onFrameSwapped() {
            if (witness.targetOutput && witness.bottomPanel.screen === witness.targetOutput
                    && witness.bottomPanel.backingWindowVisible)
                witness.bottomPainted = true;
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
