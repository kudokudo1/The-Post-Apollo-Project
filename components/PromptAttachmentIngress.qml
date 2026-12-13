import QtQuick
import QtQuick.Dialogs

// Shared picker and drop presentation. No filesystem reading, importing,
// attachment state or provider submission. Owners validate each result.
Item {
    id: ingress
    property string pickerTitle: "SELECT LOCAL FILES"
    property bool dropEnabled: false
    readonly property bool pickerVisible: picker.visible
    property var handleDrop: null
    signal filesSelected(var urls)
    signal selectionRejected()
    function openPicker() { picker.open(); }
    function closePicker() { if (picker.visible) picker.close(); }
    FileDialog {
        id: picker
        title: ingress.pickerTitle
        fileMode: FileDialog.OpenFiles
        onAccepted: ingress.filesSelected(Array.from(selectedFiles))
        onRejected: ingress.selectionRejected()
    }
    DropArea {
        anchors.fill: parent
        enabled: ingress.dropEnabled
        onDropped: drop => {
            if (typeof ingress.handleDrop !== "function") return;
            if (ingress.handleDrop(drop.hasUrls ? Array.from(drop.urls) : null,
                    drop.hasText ? drop.text : null) === true)
                drop.acceptProposedAction();
        }
    }
}
