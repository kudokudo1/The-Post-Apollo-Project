import QtQuick
import "../components"

// Loaded only after explicit WAV/MP3 import. No playback/import authority
// is transferred to the file-selection owner.
Item {
    id: pickerHost
    signal fileSelected(string fileUrl)
    signal cancelled()
    function openChooser() { return wavPicker.open(); }
    function closeChooser() { return wavPicker.close(); }
    CredenzaSelectionPicker {
        id: wavPicker
        title: "IMPORT WAV OR MP3 INTO POST-APOLLO SOUND LIBRARY"
        mode: "file"
        extensions: ["wav","mp3"]
        onSelected: urls=>pickerHost.fileSelected(urls[0])
        onCanceled: pickerHost.cancelled()
    }
}
