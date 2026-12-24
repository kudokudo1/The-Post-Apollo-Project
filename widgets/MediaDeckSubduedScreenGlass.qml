import QtQuick
import "../components"

Item {
    id: glass
    objectName: "mediaDeckGlassWash"
    property color borderInk: Colors.cyan
    property real borderStrength: 0.68
    property color backing: "transparent"
    clip: true

    function emission(alpha) {
        return Qt.rgba(borderInk.r, borderInk.g, borderInk.b,
                       borderInk.a * borderStrength * alpha);
    }

    Rectangle {
        anchors.fill: parent
        color: glass.backing
        visible: color.a > 0
    }
    Rectangle {
        id: faceEmission
        anchors.fill: parent
        // Source for the hash, not a second visible coat of ink.
        visible: false
        gradient: Gradient {
            GradientStop { position: 0; color: glass.emission(0.21) }
            GradientStop { position: 0.34; color: glass.emission(0.075) }
            GradientStop { position: 0.66; color: glass.emission(0.058) }
            GradientStop { position: 1; color: glass.emission(0.13) }
        }
    }
    TextHashGlow {
        objectName: "mediaDeckGlassWashHash"
        safeSource: requestedVisible ? faceEmission : null
        foregroundColor: glass.borderInk
        opacity: 0.62
    }
}
