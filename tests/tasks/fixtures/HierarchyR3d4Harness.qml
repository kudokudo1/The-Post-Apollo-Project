import QtQuick
import QtQuick.Window
import "../../../widgets/tasks" as Tasks
import "../../../components"

Window {
    id: root
    width: 360
    height: 560
    visible: true
    property var snapshot: ({rows:[],revision:-1})
    property string status: "FIXTURE ONLY"
    property bool applying: false
    property bool armed: false
    Tasks.TaskHierarchyPreviewPaneR3d1 {
        id: tree
        objectName: "hierarchyTree"
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: editor.top
        rows: root.snapshot.rows
        overallProgress: root.snapshot.overall || null
        projectProgress: root.snapshot.projects || []
    }
    Tasks.TaskHierarchyEditPaneR3d3 {
        id: editor
        objectName: "hierarchyEditor"
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: footer.top
        height: implicitHeight
        rows: root.snapshot.rows
        revision: root.snapshot.revision
        selectedId: tree.selectedId
        onPreviewRequested: function(proposal) {
            root.armed = fixtureHost.review(JSON.stringify(proposal))
        }
        onProposalChanged: {
            if (!proposal || !proposal.ok) {
                root.armed = false
                fixtureHost.cancel()
            }
        }
    }
    Row {
        id: footer
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        height: 32
        spacing: 4
        ActionButton {
            objectName: "applyFixture"
            width: 110
            height: 28
            label: "APPLY FIXTURE"
            accentColor: Colors.green
            available: root.armed && !root.applying
            onLeftClicked: root.applyFixture()
        }
        Tasks.TaskGlowText {
            width: Math.max(0,parent.width-114)
            height: 28
            color: Colors.cyan
            text: root.status
            elide: Text.ElideRight
        }
    }
    function applyFixture() {
        if (!armed || applying) return
        armed = false
        applying = true
        const result = JSON.parse(fixtureHost.apply())
        if (result.ok) {
            snapshot = result.snapshot
            status = "FIXTURE VERIFIED"
        } else status = result.reason
        applying = false
    }
    function reloadFixture() {
        armed = false
        fixtureHost.cancel()
        snapshot = JSON.parse(fixtureHost.snapshot())
    }
    Component.onCompleted: reloadFixture()
}
