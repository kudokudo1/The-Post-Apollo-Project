import QtQuick

// Original inventory card; no model discovery, provider access or preference writes.
Rectangle {
    id: modelEntry
    required property string modelName
    property string selectedModelName: ""
    property var equipment: null
    property var diskProfile: ({label:"?",ratio:0,comparable:false})
    property var contextProfile: ({context:"?"})
    property string observedState: "UNKNOWN"
    property bool canEquipSmall: false
    property bool canEquipBig: false
    property bool scanOffered: false
    property bool scanEnabled: false
    property var captureContext: null
    signal equipRequested(string slot, string name, var context)
    signal scanRequested(string name)
    signal invalidateGestures()
    height: 82
    color: modelEntry.selectedModelName === modelName ? Colors.dark : Colors.black
    border.width: 1
    border.color: modelEntry.selectedModelName === modelName ? Colors.magenta : Colors.cyan

    GohuText {
        anchors.left: parent.left
        anchors.leftMargin: 7
        anchors.top: parent.top
        anchors.topMargin: 7
        anchors.right: equipSmallButton.left
        anchors.rightMargin: 5
        font.pixelSize: 11
        font.bold: modelEntry.selectedModelName === modelEntry.modelName
        color: modelEntry.selectedModelName === modelEntry.modelName ? Colors.magenta : Colors.white
        text: modelEntry.modelName
        elide: Text.ElideRight
    }

    Rectangle {
        id: equipSmallButton
        anchors.right: equipBigButton.left
        anchors.rightMargin: 4
        anchors.top: parent.top
        anchors.topMargin: 4
        width: 43
        height: 23
        readonly property bool equipped: modelEntry.equipment
            && modelEntry.equipment.small === modelEntry.modelName
        color: equipped ? Colors.yellow : Colors.black
        border.width: 1
        border.color: Colors.magenta
        Accessible.name: "Equip " + modelEntry.modelName + " in Small slot"
        GohuText {
            anchors.centerIn: parent
            text: "SMALL"
            font.pixelSize: 9
            color: Colors.magenta
        }
        MouseArea {
            anchors.fill: parent
            enabled: modelEntry.canEquipSmall
            id: smallPointer
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            property var captured: null
            onPressed: captured = typeof modelEntry.captureContext === "function"
                ? modelEntry.captureContext() : null
            onCanceled: captured = null
            onEnabledChanged: captured = null
            Connections {
                target: modelEntry
                function onInvalidateGestures() { smallPointer.captured = null; }
                function onModelNameChanged() { smallPointer.captured = null; }
                function onVisibleChanged() { smallPointer.captured = null; }
            }
            onClicked: {
                const context = captured;
                captured = null;
                if (context !== null)
                    modelEntry.equipRequested("small", modelEntry.modelName, context);
            }
        }
    }
    Rectangle {
        id: equipBigButton
        anchors.right: scanModelButton.left
        anchors.rightMargin: 4
        anchors.top: parent.top
        anchors.topMargin: 4
        width: 32
        height: 23
        readonly property bool equipped: modelEntry.equipment
            && modelEntry.equipment.big === modelEntry.modelName
        color: equipped ? Colors.yellow : Colors.black
        border.width: 1
        border.color: Colors.magenta
        Accessible.name: "Equip " + modelEntry.modelName + " in Big slot"
        GohuText {
            anchors.centerIn: parent
            text: "BIG"
            font.pixelSize: 9
            color: Colors.magenta
        }
        MouseArea {
            anchors.fill: parent
            enabled: modelEntry.canEquipBig
            id: bigPointer
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            property var captured: null
            onPressed: captured = typeof modelEntry.captureContext === "function"
                ? modelEntry.captureContext() : null
            onCanceled: captured = null
            onEnabledChanged: captured = null
            Connections {
                target: modelEntry
                function onInvalidateGestures() { bigPointer.captured = null; }
                function onModelNameChanged() { bigPointer.captured = null; }
                function onVisibleChanged() { bigPointer.captured = null; }
            }
            onClicked: {
                const context = captured;
                captured = null;
                if (context !== null)
                    modelEntry.equipRequested("big", modelEntry.modelName, context);
            }
        }
    }
    Rectangle {
        id: scanModelButton
        anchors.right: parent.right
        anchors.rightMargin: 5
        anchors.top: parent.top
        anchors.topMargin: 4
        width: modelEntry.scanOffered ? 45 : 0
        visible: modelEntry.scanOffered
        height: 23
        color: Colors.black
        border.width: 1
        border.color: Colors.cyan
        Accessible.name: "Recheck Ollama inventory for " + modelEntry.modelName
        GohuText {
            anchors.centerIn: parent
            text: "SCAN"
            font.pixelSize: 9
            color: Colors.cyan
        }
        MouseArea {
            anchors.fill: parent
            enabled: modelEntry.scanEnabled
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: modelEntry.scanRequested(modelEntry.modelName)
        }
    }

    // Reported artifact size, normalized to the largest listed model.
    // This is not intelligence, unique disk consumption, or VRAM.
    GohuText {
        id: diskSizeLabel
        anchors.left: parent.left
        anchors.leftMargin: 7
        anchors.right: parent.right
        anchors.rightMargin: 7
        anchors.top: parent.top
        anchors.topMargin: 29
        height: 12
        text: "DISK REP // " + modelEntry.diskProfile.label
            + (modelEntry.diskProfile.comparable ? " / REL MAX" : "")
            + " / CTX REP " + modelEntry.contextProfile.context
        textFormat: Text.PlainText
        elide: Text.ElideRight
        font.pixelSize: 9
        color: Colors.cyan
    }
    Rectangle {
        id: diskSizeTrack
        anchors.left: diskSizeLabel.left
        anchors.right: diskSizeLabel.right
        anchors.top: diskSizeLabel.bottom
        anchors.topMargin: 2
        height: 5
        color: Colors.dark
        border.width: 1
        border.color: Colors.cyan
        Accessible.name: "Provider-reported artifact size relative to largest listed model, not intelligence"
        Rectangle {
            anchors.left: parent.left
            anchors.leftMargin: 1
            anchors.top: parent.top
            anchors.topMargin: 1
            height: Math.max(0, parent.height - 2)
            width: Math.max(0, parent.width - 2) * modelEntry.diskProfile.ratio
            visible: modelEntry.diskProfile.comparable
            color: Colors.cyan
        }
    }

    // Three distinct evidence classes. B0 only establishes
    // discovery. Live execution and B4 permission cannot
    // be inferred from the installed model list.
    Row {
        id: modelStatusBar
        anchors.left: parent.left
        anchors.leftMargin: 7
        anchors.right: parent.right
        anchors.rightMargin: 7
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 8
        height: 22
        spacing: 3
        Rectangle {
            width: (modelStatusBar.width - 6) / 3
            height: parent.height
            color: Colors.dark
            border.width: 1
            border.color: Colors.green
            GohuText {
                anchors.centerIn: parent
                text: "FOUND"
                font.pixelSize: 9
                color: Colors.green
            }
        }
        Rectangle {
            width: (modelStatusBar.width - 6) / 3
            height: parent.height
            readonly property string observedState: modelEntry.observedState
            readonly property color observedColor:
                observedState === "LOADED" ? Colors.green
                : observedState === "NOT_LOADED"
                    ? Colors.orange : Colors.cyan
            color: Colors.dark
            border.width: 1
            border.color: observedColor
            GohuText {
                anchors.centerIn: parent
                text: parent.observedState === "LOADED" ? "LOADED"
                    : parent.observedState === "NOT_LOADED" ? "IDLE"
                    : "LIVE ?"
                font.pixelSize: 9
                color: parent.observedColor
            }
        }
        Rectangle {
            width: (modelStatusBar.width - 6) / 3
            height: parent.height
            color: Colors.dark
            border.width: 1
            border.color: Colors.cyan
            GohuText {
                anchors.centerIn: parent
                text: "ACCESS ?"
                font.pixelSize: 9
                color: Colors.cyan
            }
        }
    }
}
