import QtQuick
import Quickshell

// Paint only, fitted inside the existing sidecar bezel.
Loader {
    property bool lit: Quickshell.env("POST_APOLLO_HIFI_ACTIVE_GLASS_PREVIEW") !== "0"
    active: visible && width > 0 && height > 0
    sourceComponent: lit ? litFace : subduedFace
    Component {
        id: litFace
        MediaDeckActiveScreenGlass {}
    }
    Component {
        id: subduedFace
        MediaDeckSubduedScreenGlass {}
    }
}
