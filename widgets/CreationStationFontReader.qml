import QtQuick
import "../components"

// Keep the original fixed decoder and receipt limits; only selection is shared.
CredenzaValidatedFileReader {
    helper: "scripts/hologram/creation_font_picker.py"
    title: "SELECT LOCAL PREVIEW FONT"
    extensions: ["ttf", "otf"]
    maxPayload: 2807000
    autoStart: true
    allowedStatuses: [0, 1, 65, 69, 70, 71]
}
