import QtQuick
import QtQuick.Dialogs

// Selection only; parent owns request, draft identity and storage.
Item {
    id: root
    signal selected(string url)
    signal cancelled()
    function begin() { picker.open(); }
    function cancel() { picker.close(); }
    FileDialog {
        id: picker
        title: "INSERT IMAGE // LOCAL FILE"
        fileMode: FileDialog.OpenFile
        nameFilters: ["Images (*.png *.svg *.jpg *.jpeg *.webp *.PNG *.SVG *.JPG *.JPEG *.WEBP *.gif *.bmp *.tif *.tiff *.GIF *.BMP *.TIF *.TIFF)"]
        onAccepted: root.selected(selectedFile.toString())
        onRejected: root.cancelled()
    }
}
