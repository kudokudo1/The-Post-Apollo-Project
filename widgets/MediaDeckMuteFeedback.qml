import QtQuick
import "../components"

// One palette for the deck's physical mute controls. A held key previews
// the state it will enter, while the pressed engraving itself stays dark.
QtObject {
    property bool muted: false
    property bool shownMuted: muted
    readonly property color actualInk: muted ? Colors.red : Colors.green
    readonly property color stateInk: shownMuted ? Colors.red : Colors.green
    readonly property color previewInk: muted ? Colors.green : Colors.red
}
