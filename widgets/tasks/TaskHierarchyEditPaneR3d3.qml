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
    property int destinationIndex: 0
    property var parentDone: null
    readonly property var destinations: Edit.destinations(rows, context)
    property var proposal: null
    readonly property var selection: Edit.view(rows, revision, selectedId)
    readonly property bool writeReady: false
    signal previewRequested(var request)
    implicitHeight: content.implicitHeight + 16
    function reset() {
        context = null
        action = ""
        confirmed = false
        destinationIndex = 0
        parentDone = null
        proposal = null
        titleInput.text = ""
    }
    function begin(kind) {
        if (!selection) return
        reset()
        context = selection
        action = kind
        if (kind === "renameBucket" || kind === "renameTask") titleInput.text = context.title
    }
    function review() {
        if (!context || context.id !== selectedId) return
        proposal = Edit.build(rows,revision,context,action,titleInput.text,confirmed,
            destinations.length > destinationIndex ? destinations[destinationIndex].id : undefined, parentDone)
        if (proposal.ok) previewRequested(proposal)
    }
    onSelectedIdChanged: reset()
    onRevisionChanged: reset()
    onRowsChanged: reset()
    Rectangle {
        anchors.fill: parent
        color: Colors.dark
        border.color: Colors.cyan
    }
    Column {
        id: content
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 8
        spacing: 4
        TaskGlowText {
            width: parent.width
            height: 22
            font.pixelSize: 13
            text: root.selection ? root.selection.title + " // PREVIEW" : "SELECT ITEM"
            color: Colors.magenta
            elide: Text.ElideRight
        }
        Row {
            width: parent.width
            height: 30
            spacing: 3
            Repeater {
                model: [
                    {id:"createBucket",label:"BUCKET",color:Colors.green,enabled:root.selection && root.selection.canBucket},
                    {id:"create",label:"TASK",color:Colors.green,enabled:root.selection && root.selection.canTask},
                    {id:root.selection && root.selection.canRenameTask ? "renameTask" : "renameBucket",label:"RENAME",color:Colors.yellow,enabled:root.selection && (root.selection.canRename || root.selection.canRenameTask)},
                    {id:"delete",label:"DELETE",color:Colors.red,enabled:root.selection && root.selection.canDelete}
                ]
                ActionButton {
                    required property var modelData
                    objectName: "edit-" + modelData.id
                    width: Math.max(0,(parent.width-9)/4)
                    height: 30
                    label: modelData.label
                    accentColor: modelData.color
                    available: !!modelData.enabled
                    selected: root.action === modelData.id
                    contentPadding: 2
                    labelPixelSize: 12
                    onLeftClicked: root.begin(modelData.id)
                }
            }
        }
        Row {
            width: parent.width
            height: 30
            spacing: 3
            Repeater {
                model: [
                    {id:"move",label:"MOVE",enabled:!!root.selection},
                    {id:"up",label:"↑",enabled:!!root.selection},
                    {id:"down",label:"↓",enabled:!!root.selection},
                    {id:"complete",label:root.selection && root.selection.done ? "REOPEN" : "DONE",enabled:root.selection && root.selection.canComplete},
                    {id:"detachLastSubtask",label:"DETACH",enabled:root.selection && root.selection.canDetach}
                ]
                ActionButton {
                    required property var modelData
                    objectName: "edit-" + modelData.id
                    width: Math.max(0,(parent.width-12)/5)
                    height: 30
                    label: modelData.label
                    labelPixelSize: 12
                    contentPadding: 2
                    accentColor: modelData.id === "complete" ? Colors.green : Colors.yellow
                    available: !!modelData.enabled
                    selected: root.action === modelData.id
                    onLeftClicked: root.begin(modelData.id)
                }
            }
        }
        Row {
            width: parent.width
            height: 30
            visible: root.action === "move"
            spacing: 3
            ActionButton {
                width: 26; height: 30; label: "‹"; accentColor: Colors.yellow
                available: root.destinationIndex > 0
                onLeftClicked: { root.destinationIndex--; root.proposal = null }
            }
            TaskGlowText {
                width: Math.max(0,parent.width-58); height: 30
                text: root.destinations.length ? root.destinations[root.destinationIndex].title
                    + " // " + (root.destinations[root.destinationIndex].id || "ROOT") : "NO DESTINATION"
                color: Colors.magenta; elide: Text.ElideRight
            }
            ActionButton {
                width: 26; height: 30; label: "›"; accentColor: Colors.yellow
                available: root.destinationIndex+1 < root.destinations.length
                onLeftClicked: { root.destinationIndex++; root.proposal = null }
            }
        }
        Row {
            width: parent.width
            height: 30
            visible: root.action === "detachLastSubtask"
            spacing: 4
            ActionButton {
                width: (parent.width-4)/2; height: 30; label: "PARENT OPEN"
                accentColor: Colors.yellow; selected: root.parentDone === false
                onLeftClicked: { root.parentDone = false; root.proposal = null }
            }
            ActionButton {
                width: (parent.width-4)/2; height: 30; label: "PARENT DONE"
                accentColor: Colors.green; selected: root.parentDone === true
                onLeftClicked: { root.parentDone = true; root.proposal = null }
            }
        }
        Rectangle {
            width: parent.width
            height: 30
            visible: root.context !== null && ["create","createBucket","renameTask","renameBucket"].indexOf(root.action)>=0
            color: Colors.black
            border.color: titleInput.activeFocus ? Colors.magenta : Colors.cyan
            TextInput {
                id: titleInput
                objectName: "hierarchyEditTitle"
                anchors.fill: parent
                anchors.margins: 4
                color: Colors.magenta
                font.family: "GohuFont 11 Nerd Font Mono"
                font.pixelSize: 14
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
            height: 30
            spacing: 4
            ActionButton {
                width: Math.max(0,parent.width-128)
                height: 30
                visible: root.context !== null && (root.action === "delete" || root.action === "detachLastSubtask" || (root.action === "create" && root.context.firstChild))
                labelPixelSize: 12
                label: root.confirmed ? "CONFIRMED" : root.action === "delete" ? "CONFIRM DELETE" : root.action === "detachLastSubtask" ? "CONFIRM DETACH" : "CONFIRM GROUP"
                accentColor: Colors.yellow
                selected: root.confirmed
                onLeftClicked: { root.confirmed = !root.confirmed; root.proposal = null }
            }
            ActionButton {
                width: 82
                height: 30
                objectName: "reviewHierarchyEdit"
                labelPixelSize: 12
                label: "REVIEW"
                accentColor: Colors.yellow
                available: root.context !== null
                onLeftClicked: root.review()
            }
            ActionButton {
                width: 38
                height: 30
                label: "×"
                accentColor: Colors.red
                onLeftClicked: root.reset()
            }
        }
        TaskGlowText {
            width: parent.width
            height: 20
            font.pixelSize: 12
            color: root.proposal && !root.proposal.ok ? Colors.orange : Colors.cyan
            text: root.proposal ? root.proposal.ok ? "REQUEST PREVIEW // NO WRITE" : root.proposal.reason : "FIXTURE ONLY // NO SAVE"
            elide: Text.ElideRight
        }
    }
}
