import QtQuick
import "../../components"
import "TaskHierarchyPreviewPolicyR3d1.js" as Navigation

// Isolated display candidate. No live store, write API, or production mount.
FocusScope {
    id: root
    property var rows: []
    property var collapsedIds: []
    property string selectedId: ""
    readonly property var visibleRows: Navigation.visibleRows(rows, collapsedIds)
    readonly property bool writeReady: false
    function revealSelection() {
        const index = visibleRows.findIndex(function(row) { return row.id === selectedId })
        if (index >= 0) list.positionViewAtIndex(index, ListView.Contain)
    }
    function select(id) {
        selectedId = Navigation.selection(rows, collapsedIds, id)
    }
    function navigate(key) {
        const visible = visibleRows
        if (!visible.length) return false
        const index = visible.findIndex(function(row) { return row.id === selectedId })
        if (key === Qt.Key_Down || key === Qt.Key_Up) {
            const next = index < 0 ? 0 : Math.max(0, Math.min(visible.length - 1,
                index + (key === Qt.Key_Down ? 1 : -1)))
            select(visible[next].id)
        } else if (key === Qt.Key_Left || key === Qt.Key_Right) {
            if (index < 0) { select(visible[0].id); return true }
            const row = visible[index]
            const expanded = Navigation.hasChildren(rows, row.id)
                && collapsedIds.indexOf(row.id) < 0
            if (key === Qt.Key_Left) {
                if (expanded) toggle(row.id)
                else if (row.parentId !== null) select(row.parentId)
            } else if (Navigation.hasChildren(rows, row.id)) {
                if (!expanded) toggle(row.id)
                else if (index + 1 < visible.length
                         && visible[index + 1].parentId === row.id)
                    select(visible[index + 1].id)
            }
        } else return false
        return true
    }
    Keys.onPressed: function(event) {
        if (navigate(event.key)) event.accepted = true
    }
    onSelectedIdChanged: Qt.callLater(revealSelection)
    onVisibleRowsChanged: Qt.callLater(revealSelection)
    function toggle(id) {
        collapsedIds = Navigation.toggle(rows, collapsedIds, id)
        select(selectedId)
    }
    onRowsChanged: select(selectedId)
    Rectangle { anchors.fill: parent; color: Colors.black }
    TaskGlowText {
        id: header
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 24
        text: "HIERARCHY // PREVIEW ONLY"
        color: Colors.magenta
        font.pixelSize: 12
        elide: Text.ElideRight
    }
    ListView {
        id: list
        objectName: "hierarchyList"
        anchors.top: header.bottom
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.rightMargin: 20
        clip: true
        spacing: 3
        boundsBehavior: Flickable.StopAtBounds
        model: root.visibleRows
        delegate: Item {
            id: slot
            required property var modelData
            width: list.width
            height: 30
            readonly property bool expandable: Navigation.hasChildren(root.rows, modelData.id)
            readonly property int indent: Math.min(modelData.depth * 12, Math.max(0, width - 112))
            ActionButton {
                id: expand
                objectName: "expand-" + slot.modelData.id
                x: 8 + slot.indent
                width: 24
                height: 26
                anchors.verticalCenter: parent.verticalCenter
                label: root.collapsedIds.indexOf(slot.modelData.id) >= 0 ? "+" : "−"
                accentColor: Colors.yellow
                contentPadding: 2
                available: slot.expandable
                visible: slot.expandable
                onLeftClicked: { root.forceActiveFocus(); root.toggle(slot.modelData.id) }
            }
            ActionButton {
                objectName: "select-" + slot.modelData.id
                x: expand.x + expand.width + 4
                width: Math.max(0, slot.width - x - 8)
                height: 26
                anchors.verticalCenter: parent.verticalCenter
                label: (slot.modelData.kind === "bucket" ? "□ " : slot.expandable ? "◇ " : "· ")
                       + String(slot.modelData.title || slot.modelData.id)
                accentColor: slot.modelData.kind === "bucket" ? Colors.magenta : Colors.cyan
                selected: root.selectedId === slot.modelData.id
                labelHorizontalAlignment: Text.AlignLeft
                labelPixelSize: 11
                onLeftClicked: { root.forceActiveFocus(); root.select(slot.modelData.id) }
            }
            Rectangle {
                anchors.bottom: parent.bottom
                x: 8
                width: Math.max(0, parent.width - 16)
                height: 1
                color: Colors.cyan
                opacity: 0.45
            }
        }
    }
    NeonScrollBar {
        flickable: list
        accountForContentOrigin: true
        anchors.top: list.top
        anchors.bottom: list.bottom
        anchors.right: parent.right
        width: 18
        handleColor: Colors.magenta
        handleStyle: "star"
        railColor: Colors.cyan
    }
}
