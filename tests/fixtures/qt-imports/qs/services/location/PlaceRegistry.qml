pragma Singleton
import QtQuick

// Bare Qt visual fixtures deliberately have no location owner or data.
// Explicit unavailable read-only fixture; not installed by Quickshell.
QtObject {
    readonly property string storageState: "empty"
    readonly property var effectivePlace: null
}
