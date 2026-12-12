import QtQuick
import "../../components"
import "TaskHierarchyPreviewPolicyR3d1.js" as Navigation

// Isolated display candidate. No live store, write API, or production mount.
FocusScope {
    id: root
    property var rows: []
    property var overallProgress: null
    property var projectProgress: []
    readonly property var selectedProjectProgress: {
        const row = rows.find(r=>r.id===selectedId)
        return row ? projectProgress.find(p=>p.id===row.projectId) || null : null
    }
    property var collapsedIds: []
    property string selectedId: ""
    readonly property var visibleRows: Navigation.visibleRows(rows, collapsedIds)
    readonly property bool writeReady: false
    readonly property real preferredHeight: header.height + summary.implicitHeight
        + visibleRows.reduce((sum,row)=>sum+(row.progress ? 54 : 34),0)
        + Math.max(0,visibleRows.length-1)*list.spacing + 4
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
        height: 28
        text: "HIERARCHY // PREVIEW ONLY"
        color: Colors.magenta
        font.pixelSize: 14
        elide: Text.ElideRight
    }
    Column {
        id: summary
        anchors.top: header.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 8
        anchors.rightMargin: 20
        spacing: 2
        TaskHierarchyProgressR3e {
            objectName: "workspaceProgress"
            width: parent.width
            height: visible ? 22 : 0
            visible: root.overallProgress !== null
            progress: root.overallProgress
            caption: "WORKSPACE"
        }
        TaskHierarchyProgressR3e {
            objectName: "projectProgress"
            width: parent.width
            height: visible ? 22 : 0
            visible: root.selectedProjectProgress !== null
            progress: root.selectedProjectProgress
            caption: root.selectedProjectProgress ? root.selectedProjectProgress.name : ""
        }
    }
    ListView {
        id: list
        objectName: "hierarchyList"
        anchors.top: summary.bottom
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.rightMargin: 20
        clip: true
        onHeightChanged: Qt.callLater(root.revealSelection)
        spacing: 3
        boundsBehavior: Flickable.StopAtBounds
        model: root.visibleRows
        delegate: Item {
            id: slot
            required property var modelData
            width: list.width
            height: hasProgress ? 54 : 34
            readonly property bool hasProgress: !!modelData.progress
            readonly property bool expandable: Navigation.hasChildren(root.rows, modelData.id)
            readonly property int indent: Math.min(modelData.depth * 12, Math.max(0, width - 112))
            ActionButton {
                id: expand
                objectName: "expand-" + slot.modelData.id
                x: 8 + slot.indent
                width: 24
                height: 30
                y: 2
                label: root.collapsedIds.indexOf(slot.modelData.id) >= 0 ? "+" : "−"
                accentColor: Colors.yellow
                contentPadding: 2
                labelPixelSize: 14
                available: slot.expandable
                visible: slot.expandable
                onLeftClicked: { root.forceActiveFocus(); root.toggle(slot.modelData.id) }
            }
            ActionButton {
                objectName: "select-" + slot.modelData.id
                x: expand.x + expand.width + 4
                width: Math.max(0, slot.width - x - 8)
                height: 30
                y: 2
                label: (slot.modelData.kind === "bucket" ? "□ " : slot.expandable ? "◇ " : "· ")
                       + String(slot.modelData.title || slot.modelData.id)
                accentColor: slot.modelData.kind === "bucket" ? Colors.magenta : Colors.cyan
                selected: root.selectedId === slot.modelData.id
                labelHorizontalAlignment: Text.AlignLeft
                labelPixelSize: 14
                onLeftClicked: { root.forceActiveFocus(); root.select(slot.modelData.id) }
            }
            TaskHierarchyProgressR3e {
                objectName: "progress-" + slot.modelData.id
                x: expand.x + expand.width + 4
                y: 33
                width: Math.max(0,slot.width-x-8)
                height: 20
                visible: slot.hasProgress
                progress: slot.modelData.progress || null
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
