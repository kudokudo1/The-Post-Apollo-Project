import QtQuick
import "../components"

// Both modes can opt in to the same molded socket without changing the
// full Mixer or the standalone stream-gain presentation.
ActionButton {
    property var moldedVolumePlastic: null
    readonly property int moldedVolumeWidth: 126
    labelPixelSize: 9
    accentColor: Colors.cyan
    idleFillColor: moldedVolumePlastic ? moldedVolumePlastic.base : Colors.black
    idleBorderColor: moldedVolumePlastic ? moldedVolumePlastic.edge : accentColor
    raisedUnavailableMoldedCap: true
    moldedInkStates: moldedVolumePlastic !== null
    plasticMaterial: moldedVolumePlastic
}
