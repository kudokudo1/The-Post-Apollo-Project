import QtQuick
import "../components"

// Keep the original fixed decoder and receipt limits; only selection is shared.
CredenzaValidatedFileReader {
    helper: "scripts/hologram/creation_icon_picker.py"
    title: "SELECT LOCAL PNG ICON"
    extensions: ["png"]
    maxPayload: 410000
    autoStart: true
    allowedStatuses: [0, 1, 65, 69, 78]
}
