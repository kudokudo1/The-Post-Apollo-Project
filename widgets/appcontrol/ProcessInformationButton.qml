import QtQuick
import "../../components"

// Preserve the process-specific accessible name and caller-owned actions.
SoulButton {
    Accessible.name: soulName + " // Process information"
}
