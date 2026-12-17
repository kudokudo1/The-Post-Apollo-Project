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
    property bool sent: false
    onTargetOutputChanged: if (!sent) {
        topPainted = false;
        bottomPainted = false;
    }
    readonly property bool bothPainted: topPainted && bottomPainted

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
    onBothPaintedChanged: if (bothPainted && !sent) {
        sent = true;
        handoff.running = true;
    }
    Process {
        id: handoff
        command: ["/usr/bin/python3", Quickshell.env("POST_APOLLO_STARTUP_HELPER"), "--ready"]
    }
}
