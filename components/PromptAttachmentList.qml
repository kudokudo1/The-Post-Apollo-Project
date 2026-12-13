import QtQuick
import QtQuick.Layouts

// Presentation only. Selection metadata, lease custody and all file reads
// remain with the mounting owner. Capture original row context at press.
ColumnLayout {
    id: attachments
    property var rows: []
    property var pendingImport: null
    property var lease: null
    property string surface: ""
    property bool inputReady: false
    property bool importAllowed: false
    signal insertRequested(double rowId, var capturedLease, string capturedSurface)
    signal removeRequested(double rowId, var capturedLease, string capturedSurface)
    visible: rows.length > 0
    spacing: 2
    Repeater {
        model: attachments.rows
        RowLayout {
            required property var modelData
            Layout.fillWidth: true
            GohuText {
                Layout.fillWidth: true
                text: modelData.label + (attachments.pendingImport && attachments.pendingImport.id === modelData.id
                    ? " // READING" : " // NOT LOADED")
                color: Colors.orange
                elide: Text.ElideRight
            }
            ActionButton {
                objectName: "promptAttachmentInsert"
                property var capturedLease: null
                property string capturedSurface: ""
                Layout.preferredWidth: 64
                Layout.preferredHeight: 28
                visible: /[.](txt|md|markdown)$/i.test(modelData.label)
                label: "INSERT"
                accentColor: Colors.cyan
                available: attachments.inputReady && !!attachments.lease
                    && !attachments.pendingImport && attachments.importAllowed
                onPressStateChanged: pressed => {
                    if (pressed) {
                        capturedLease = attachments.lease;
                        capturedSurface = attachments.surface;
                    }
                }
                onLeftClicked: {
                    attachments.insertRequested(modelData.id, capturedLease, capturedSurface);
                    capturedLease = null;
                    capturedSurface = "";
                }
            }
            ActionButton {
                objectName: "promptAttachmentRemove"
                property var capturedLease: null
                property string capturedSurface: ""
                Layout.preferredWidth: 64
                Layout.preferredHeight: 28
                label: "REMOVE"
                accentColor: Colors.red
                available: attachments.inputReady && !!attachments.lease
                onPressStateChanged: pressed => {
                    if (pressed) {
                        capturedLease = attachments.lease;
                        capturedSurface = attachments.surface;
                    }
                }
                onLeftClicked: {
                    attachments.removeRequested(modelData.id, capturedLease, capturedSurface);
                    capturedLease = null;
                    capturedSurface = "";
                }
            }
        }
    }
}
