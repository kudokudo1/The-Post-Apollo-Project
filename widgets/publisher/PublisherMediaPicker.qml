import QtQuick
import "../../components"

// Selection only; the Publisher probe still verifies the exact local file.
Item {
    id: picker
    signal fileSelected(string fileUrl)
    signal cancelled()
    function openChooser() { return dialog.open(); }
    function closeChooser() { return dialog.close(); }
    CredenzaSelectionPicker {
        id: dialog
        title: "POST-APOLLO PUBLISHER // LINK LOCAL MEDIA"
        mode: "file"
        extensions: ["png","jpg","jpeg","webp","mp4","webm","mov"]
        onSelected: urls=>picker.fileSelected(urls[0])
        onCanceled: picker.cancelled()
    }
}
