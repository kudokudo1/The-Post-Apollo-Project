pragma Singleton
import QtQuick

// Presentation-only bridge to the shell's existing Prism window.
// No second window or independent open-state owner.
QtObject {
    property bool hostAvailable: false
    property bool menuOpen: false
    signal toggleRequested()
}
