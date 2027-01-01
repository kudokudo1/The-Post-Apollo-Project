import QtQuick
import "../components"

// Keep the original fixed decoder and receipt limits; only selection is shared.
CredenzaValidatedFileReader {
    helper: "scripts/hologram/creation_picture_picker.py"
    title: "SELECT LOCAL PALETTE PICTURE"
    extensions: ["png", "jpg", "jpeg", "webp"]
    maxPayload: 65536
    autoStart: true
    allowedStatuses: [0, 1, 65, 69, 78]
}
