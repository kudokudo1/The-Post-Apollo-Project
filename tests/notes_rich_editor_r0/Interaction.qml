import QtQuick
import QtQuick.Window
import QtQuick.Controls

Window {
    id: root
    width: 640
    height: 400
    visible: true
    property string inputMarkdown: "Synthetic"
    property int resetSerial: 0
    readonly property string markdown: editor.text
    readonly property string selection: editor.selectedText
    onResetSerialChanged: editor.text = inputMarkdown
    Button {
        x: 4; y: 4; width: 82; height: 34
        text: "Bold"
        focusPolicy: Qt.NoFocus
        onClicked: {
            let start = editor.selectionStart
            let end = editor.selectionEnd
            let selected = editor.selectedText
            if (end <= start || selected.length === 0) return
            // Test a QML-only operation, not a generic rich-text formatting API.
            editor.remove(start, end)
            editor.insert(start, "**" + selected + "**")
            editor.forceActiveFocus()
        }
    }
    Button {
        x: 4; y: 39; width: 82; height: 32
        text: "Task"
        focusPolicy: Qt.NoFocus
        onClicked: {
            // Narrow synthetic fixture only. Not a production Markdown parser.
            let body = editor.text
            if (body.indexOf("- [ ] Synthetic task") !== -1)
                editor.text = body.replace("- [ ] Synthetic task", "- [x] Synthetic task")
            else if (body.indexOf("- [x] Synthetic task") !== -1)
                editor.text = body.replace("- [x] Synthetic task", "- [ ] Synthetic task")
        }
    }
    TextEdit {
        id: editor
        x: 12; y: 82; width: 610; height: 300
        font.pixelSize: 18
        textFormat: TextEdit.MarkdownText
        text: "Synthetic"
        selectByMouse: true
        focus: true
        wrapMode: TextEdit.Wrap
    }
}
