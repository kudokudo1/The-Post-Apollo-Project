import QtQuick
import "../components"

// Keep the original fixed decoder and receipt limits; only selection is shared.
CredenzaValidatedFileReader {
    helper: "scripts/hologram/creation_svg_picker.py"
    title: "SELECT EDITABLE SVG FORM"
    extensions: ["svg"]
    maxPayload: 65536
    autoStart: false
    allowedStatuses: [0, 1, 65, 69]
}
