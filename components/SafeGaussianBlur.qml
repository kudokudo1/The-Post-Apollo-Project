import QtQuick
import Qt5Compat.GraphicalEffects

// RGB-preserving sibling of SafeDropShadow. Never sample an item in another
// or departed window, and release the native effect source before retirement.
// Unlike DropShadow this preserves the sampled glyph's actual multiple inks.
GaussianBlur {
    id: root
    property Item safeSource: null
    property bool requestedVisible: true
    readonly property bool sourceAttached: requestedVisible && safeSource !== null
        && Window.window !== null && safeSource.Window.window === Window.window
    source: sourceAttached ? safeSource : null
    visible: requestedVisible && sourceAttached
    Component.onDestruction: source = null
}
