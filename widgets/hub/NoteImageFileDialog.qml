import QtQuick
import "../../components"

// Selection only; parent owns request, draft identity and storage.
Item {
    id: root
    signal selected(string url)
    signal cancelled()
    function begin() { return picker.open(); }
    function cancel() { return picker.close(); }
    CredenzaSelectionPicker {
        id: picker
        title: "INSERT IMAGE // LOCAL FILE"
        mode: "file"
        extensions: ["png","svg","jpg","jpeg","webp","gif","bmp","tif","tiff"]
        onSelected: urls=>root.selected(urls[0])
        onCanceled: root.cancelled()
    }
}
