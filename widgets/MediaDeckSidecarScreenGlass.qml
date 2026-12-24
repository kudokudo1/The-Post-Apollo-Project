import QtQuick
import Quickshell

// Paint only, fitted inside the existing sidecar bezel.
Loader {
    id: screenGlass
    property real topCut: 0
    property real bottomCut: 0
    property bool lit: Quickshell.env("POST_APOLLO_HIFI_ACTIVE_GLASS_PREVIEW") !== "0"
    active: visible && width > 0 && height > 0
    sourceComponent: lit ? litFace : subduedFace
    Component {
        id: litFace
        MediaDeckActiveScreenGlass { topCut: screenGlass.topCut; bottomCut: screenGlass.bottomCut }
    }
    Component {
        id: subduedFace
        MediaDeckSubduedScreenGlass { topCut: screenGlass.topCut; bottomCut: screenGlass.bottomCut }
    }
}
