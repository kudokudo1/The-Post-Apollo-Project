import QtQuick
import QtQuick.Controls
import "NoteChecklistPolicy.js" as Checklist
import "../../services/hub/ApolloHubNotesPolicy.js" as NotesPolicy

// Presentation only. The parent owns the single draft and all save operations.
Flickable {
    id: root
    property string sourceBody: ""
    property bool writable: false
    property color textColor: "white"
    property color accentColor: "#ff00ff"
    property color backgroundColor: "black"
    readonly property var segments: Checklist.segments(sourceBody)
    readonly property int taskCount: segments.filter(s=>s.kind==="task").length
    readonly property int completedCount: segments.filter(s=>s.kind==="task" && s.task.checked).length
    signal toggleRequested(string expected, int offset, bool checked)
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    contentWidth: width
    contentHeight: Math.max(height, content.implicitHeight + 4)

    Column {
        id: content
        width: root.width
        spacing: 3
        Text {
            visible: root.taskCount > 0
            width: parent.width
            text: root.completedCount + " / " + root.taskCount + " CHECKLIST ITEMS // SAVE TO KEEP"
            color: root.accentColor
            font.pixelSize: 11
            wrapMode: Text.Wrap
        }
        Repeater {
            model: root.taskCount > 0 ? root.segments : [{kind:"text",text:root.sourceBody}]
            delegate: Loader {
                required property var modelData
                width: content.width
                sourceComponent: modelData.kind === "task" ? taskComponent : textComponent
                property var segment: modelData
                property string expectedBody: root.sourceBody
            }
        }
    }
    Component {
        id: textComponent
        TextEdit {
            width: parent.width
            height: contentHeight
            readOnly: true
            selectByMouse: true
            wrapMode: TextEdit.Wrap
            textFormat: TextEdit.RichText
            color: root.textColor
            font.pixelSize: 14
            text: parent.segment.text.length<=65536 ? NotesPolicy.markdownPreview(parent.segment.text) : NotesPolicy.boundedMarkdownPreview(parent.segment.text)
        }
    }
    Component {
        id: taskComponent
        CheckBox {
            id: taskControl
            objectName: "notesReadTask"
            property var row: parent.segment.task
            // Declarative model state is the authority; click is only a request.
            checked: row.checked
            enabled: root.writable
            width: parent.width
            padding: 2
            leftPadding: 2 + row.indent * 8
            spacing: 8
            text: row.label
            Accessible.name: row.label
            indicator: Rectangle {
                x: taskControl.leftPadding
                y: (taskControl.height-height)/2
                width: 18; height: 18
                color: root.backgroundColor
                border.color: taskControl.enabled ? root.accentColor : root.textColor
                border.width: taskControl.activeFocus ? 2 : 1
                radius: 3
                Text {
                    anchors.centerIn: parent
                    text: taskControl.row.checked ? "✓" : ""
                    color: root.accentColor
                    font.pixelSize: 16
                }
            }
            contentItem: Text {
                text: NotesPolicy.previewInline(taskControl.row.label)
                textFormat: Text.RichText
                color: root.textColor
                font.pixelSize: 14
                leftPadding: taskControl.indicator.width + taskControl.spacing
                wrapMode: Text.Wrap
                verticalAlignment: Text.AlignVCenter
            }
            background: null
            onClicked: {
                root.toggleRequested(parent.expectedBody,row.offset,!row.checked)
                // Restore the binding even when the parent denies the request.
                checked = Qt.binding(function(){return row.checked})
            }
        }
    }
}
