import QtQuick
import QtQuick.Controls.Basic
import "../components"

FocusScope {
    id: queue
    objectName: "mediaDeckQueueView"
    required property var controller
    required property var plastic
    readonly property var rows: controller?.deckQueue?.items || []
    property var selectedRow: null
    readonly property bool canPlay: selectedRow && typeof selectedRow.ref?.id === "string"
        && selectedRow.ref.source === "local-mpd" && !selectedRow.ref.id.includes("://")
        && rows.some(item => item.queueId === selectedRow.queueId && item.ref?.id === selectedRow.ref.id)
        && !controller.activeRequest
    onVisibleChanged: if (!visible) selectedRow = null
    onControllerChanged: selectedRow = null
    Timer {
        interval: 1800
        running: queue.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: queue.controller?.readDeckQueue()
    }
    ListView {
        id: list
        objectName: "mediaDeckQueueRows"
        anchors { top: parent.top; left: parent.left; right: parent.right; bottom: controls.top; bottomMargin: 3 }
        clip: true
        spacing: 1
        model: queue.visible ? queue.rows : []
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar { }
        delegate: Rectangle {
            id: line
            required property int index
            required property var modelData
            readonly property bool selected: queue.selectedRow?.queueId === modelData.queueId
                && queue.selectedRow?.ref?.id === modelData.ref?.id
            width: list.width - 9
            height: 20
            color: selected ? "#34233D" : "transparent"
            GohuText {
                anchors { fill: parent; leftMargin: 3 }
                verticalAlignment: Text.AlignVCenter
                color: line.selected ? Colors.orange : Colors.white
                font.pixelSize: 11
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: (line.index + 1) + "  " + (String(line.modelData.ref?.id || "").includes("://")
                    ? "LIVE STREAM" : String(line.modelData.title || "(UNTITLED)"))
            }
            Accessible.role: Accessible.ListItem
            Accessible.name: String(modelData.ref?.id || "").includes("://")
                ? "Live stream" : String(modelData.title || "Untitled")
            TapHandler { onTapped: queue.selectedRow = line.modelData }
        }
    }
    Item {
        id: controls
        anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
        height: 23
        ActionButton {
            objectName: "mediaDeckQueuePlay"
            anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
            width: 105
            plasticMaterial: queue.plastic
            moldedInkStates: true
            idleFillColor: queue.plastic.base
            idleBorderColor: queue.plastic.edge
            label: "PLAY SELECTED"
            labelPixelSize: 9
            available: !!queue.canPlay
            onTriggered: if (queue.canPlay) queue.controller.playDeckQueueRow(queue.selectedRow)
        }
        GohuText {
            anchors { left: parent.left; right: parent.right; rightMargin: 109; verticalCenter: parent.verticalCenter }
            color: Colors.cyan
            font.pixelSize: 10
            elide: Text.ElideRight
            text: queue.controller?.errorText || (!queue.controller?.permittedRoute ? "QUEUE UNAVAILABLE"
                : !queue.controller?.deckQueue ? "READING QUEUE…" : queue.rows.length + " IN QUEUE")
        }
    }
}
