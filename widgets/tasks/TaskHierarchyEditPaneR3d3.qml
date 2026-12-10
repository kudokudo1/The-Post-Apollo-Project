import QtQuick
import "../../components"
import "TaskHierarchyEditPolicyR3d3.js" as Edit

// Isolated request review, no live mutation endpoint.
Item {
    id: root
    property var rows: []
    property int revision: -1
    property string selectedId: ""
    property var context: null
    property string action: ""
    property bool confirmed: false
    property var proposal: null
    readonly property var selection: Edit.view(rows, revision, selectedId)
    readonly property bool writeReady: false
    signal previewRequested(var request)
    implicitHeight: 146
    function reset() {
        context = null
        action = ""
        confirmed = false
        proposal = null
        titleInput.text = ""
    }
    function begin(kind) {
        if (!selection) return
        reset()
        context = selection
        action = kind
        if (kind === "renameBucket") titleInput.text = context.title
    }
    function review() {
        if (!context || context.id !== selectedId) return
        proposal = Edit.build(rows,revision,context,action,titleInput.text,confirmed)
        if (proposal.ok) previewRequested(proposal)
    }
    onSelectedIdChanged: reset()
    onRevisionChanged: reset()
    onRowsChanged: reset()
    Column {
        anchors.fill: parent
        spacing: 4
        TaskGlowText {
            width: parent.width
            height: 20
            text: root.selection ? root.selection.title + " // PREVIEW" : "SELECT ITEM"
            color: Colors.magenta
            elide: Text.ElideRight
        }
        Row {
            width: parent.width
            height: 26
            spacing: 3
            Repeater {
                model: [
                    {id:"createBucket",label:"BUCKET",color:Colors.green,enabled:root.selection && root.selection.canBucket},
                    {id:"create",label:"TASK",color:Colors.green,enabled:root.selection && root.selection.canTask},
                    {id:"renameBucket",label:"RENAME",color:Colors.yellow,enabled:root.selection && root.selection.canRename},
                    {id:"delete",label:"DELETE",color:Colors.red,enabled:root.selection && root.selection.canDelete}
                ]
                ActionButton {
                    required property var modelData
                    objectName: "edit-" + modelData.id
                    width: Math.max(0,(parent.width-9)/4)
                    height: 26
                    label: modelData.label
                    accentColor: modelData.color
                    available: !!modelData.enabled
                    selected: root.action === modelData.id
                    contentPadding: 2
                    onLeftClicked: root.begin(modelData.id)
                }
            }
        }
        Rectangle {
            width: parent.width
            height: 26
            visible: root.context !== null && root.action !== "delete"
            color: Colors.black
            border.color: titleInput.activeFocus ? Colors.magenta : Colors.cyan
            TextInput {
                id: titleInput
                objectName: "hierarchyEditTitle"
                anchors.fill: parent
                anchors.margins: 4
                color: Colors.magenta
                font.family: "GohuFont 11 Nerd Font Mono"
                font.pixelSize: 11
                maximumLength: 160
                clip: true
                selectByMouse: true
                selectionColor: Colors.yellow
                selectedTextColor: Colors.orange
                onTextChanged: root.proposal = null
            }
        }
        Row {
            width: parent.width
            height: 26
            spacing: 4
            ActionButton {
                width: Math.max(0,parent.width-116)
                height: 26
                visible: root.context !== null && (root.action === "delete" || (root.action === "create" && root.context.firstChild))
                label: root.confirmed ? "CONFIRMED" : root.action === "delete" ? "CONFIRM DELETE" : "CONFIRM GROUP"
                accentColor: Colors.yellow
                selected: root.confirmed
                onLeftClicked: { root.confirmed = !root.confirmed; root.proposal = null }
            }
            ActionButton {
                width: 70
                height: 26
                objectName: "reviewHierarchyEdit"
                label: "REVIEW"
                accentColor: Colors.yellow
                available: root.context !== null
                onLeftClicked: root.review()
            }
            ActionButton {
                width: 38
                height: 26
                label: "×"
                accentColor: Colors.red
                onLeftClicked: root.reset()
            }
        }
        TaskGlowText {
            width: parent.width
            height: 18
            color: root.proposal && !root.proposal.ok ? Colors.orange : Colors.cyan
            text: root.proposal ? root.proposal.ok ? "REQUEST PREVIEW // NO WRITE" : root.proposal.reason : "FIXTURE ONLY // NO SAVE"
            elide: Text.ElideRight
        }
    }
}
