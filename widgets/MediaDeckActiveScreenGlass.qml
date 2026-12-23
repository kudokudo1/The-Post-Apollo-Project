import QtQuick
import "../components"

// Flat H6 screen glass pilot: the PX-7 optical material's clear transmission,
// blue grazing edge, and directional reflection, without a sphere's geometry.
// Paint only. The owning pocket clips/mounts it behind all controls and ink.
Item {
    id: glass
    objectName: "mediaDeckActiveScreenGlass"
    property color borderInk: Colors.cyan
    property real borderStrength: 0.68
    clip: true

    // Keep the dark display beneath the glass. The center transmits; the
    // cooler shoulder and reflected light give a powered surface some depth.
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(.23,.41,.66,.34) }
            GradientStop { position: .16; color: Qt.rgba(.17,.30,.54,.23) }
            GradientStop { position: .51; color: Qt.rgba(.14,.24,.43,.16) }
            GradientStop { position: .83; color: Qt.rgba(.15,.26,.48,.20) }
            GradientStop { position: 1; color: Qt.rgba(.20,.34,.57,.31) }
        }
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Qt.rgba(.16,.44,.74,.29) }
            GradientStop { position: .09; color: Qt.rgba(.23,.46,.71,.075) }
            GradientStop { position: .5; color: "transparent" }
            GradientStop { position: .91; color: Qt.rgba(.20,.38,.65,.045) }
            GradientStop { position: 1; color: Qt.rgba(.15,.34,.66,.20) }
        }
    }

    function emission(alpha) {
        return Qt.rgba(borderInk.r, borderInk.g, borderInk.b,
                       borderInk.a * borderStrength * alpha);
    }
    // Sample the whole face with the canonical undersampled TextHashGlow.
    // Its radius/samples are inherited from VisualLanguage, not a drawn grid.
    Rectangle {
        id: faceEmission
        anchors.fill: parent
        visible: false
        gradient: Gradient {
            GradientStop { position: 0; color: glass.emission(.35) }
            GradientStop { position: .24; color: glass.emission(.23) }
            GradientStop { position: .60; color: glass.emission(.17) }
            GradientStop { position: 1; color: glass.emission(.27) }
        }
    }
    TextHashGlow {
        objectName: "mediaDeckActiveScreenGlassHash"
        safeSource: requestedVisible ? faceEmission : null
        foregroundColor: glass.borderInk
    }
}
