import QtQuick
import "../components"

// Opt-in FX keyboard momentary gesture over the existing accessible,
// pointer/keyboard PlaybackTransportKey. All other presses retain click.
PlaybackTransportKey {
    id:key
    property bool freezeKeyboardMode: false
    property bool freezeGesture: false
    signal freezeHeld(bool down)
    signal ordinaryTriggered()
    onKeyHeldChanged: {
        if (keyHeld) {
            freezeGesture = available && freezeKeyboardMode;
            if (freezeGesture) freezeHeld(true);
        } else if (freezeGesture) {
            freezeHeld(false);
            // DeckButton's ordinary triggered() is synchronous on release.
            // Consume only this real key release, then retire the witness.
            Qt.callLater(()=>{ if (!key.keyHeld) key.freezeGesture=false; });
        }
    }
    onFreezeKeyboardModeChanged: if (!freezeKeyboardMode && freezeGesture)
        freezeHeld(false)
    onTriggered: if (available && !freezeGesture) ordinaryTriggered()
}
