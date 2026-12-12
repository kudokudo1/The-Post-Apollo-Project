import QtQuick
import QtQuick.Window
import "../../../widgets/tasks" as Tasks
import "../../../components"

Window {
    id: root
    width: 360
    height: 560
    visible: true
    color: Colors.black
    property var snapshot: ({rows:[],revision:-1})
    property string status: "FIXTURE ONLY"
    property bool applying: false
    property bool armed: false
    Item {
        id: surface
        objectName: "previewSurface"
        anchors.top: parent.top
        anchors.topMargin: 8
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.max(0,Math.min(680,root.width-16))
        height: Math.max(0,root.height-16)
    Tasks.TaskHierarchyPreviewPaneR3d1 {
        id: tree
        objectName: "hierarchyTree"
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: Math.max(0,Math.min(preferredHeight,surface.height-editor.height-footer.height-12))
        rows: root.snapshot.rows
        overallProgress: root.snapshot.overall || null
        projectProgress: root.snapshot.projects || []
    }
    Tasks.TaskHierarchyEditPaneR3d3 {
        id: editor
        objectName: "hierarchyEditor"
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: tree.bottom
        anchors.topMargin: 6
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
        objectName: "fixtureFooter"
        anchors.top: editor.bottom
        anchors.topMargin: 6
        anchors.left: parent.left
        anchors.right: parent.right
        height: 32
        spacing: 4
        ActionButton {
            objectName: "applyFixture"
            width: 138
            height: 32
            labelPixelSize: 12
            label: "APPLY FIXTURE"
            accentColor: Colors.green
            available: root.armed && !root.applying
            onLeftClicked: root.applyFixture()
        }
        Tasks.TaskGlowText {
            width: Math.max(0,parent.width-142)
            height: 28
            color: Colors.cyan
            font.pixelSize: 12
            text: root.status
            elide: Text.ElideRight
        }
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
