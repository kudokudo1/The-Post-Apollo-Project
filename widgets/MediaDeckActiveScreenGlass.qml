import QtQuick
import QtQuick.Shapes
import "../components"

// Flat H6 screen glass pilot: the PX-7 optical material's clear transmission,
// blue grazing edge, and directional reflection, without a sphere's geometry.
// Paint only. The owning pocket clips/mounts it behind all controls and ink.
Item {
    id: glass
    objectName: "mediaDeckActiveScreenGlass"
    property real topCut: 0
    property real bottomCut: 0
    property color borderInk: Colors.cyan
    property real borderStrength: 0.68
    clip: true

    // Keep the dark display beneath the glass. The center transmits; the
    // cooler shoulder and reflected light give a powered surface some depth.
    MediaDeckGlassFaceShape {
        topCut: glass.topCut; bottomCut: glass.bottomCut
        anchors.fill: parent
        fillGradient: LinearGradient {
            x1: 0; y1: 0; x2: 0; y2: glass.height
            GradientStop { position: 0; color: Qt.rgba(.23,.41,.66,.34) }
            GradientStop { position: .16; color: Qt.rgba(.17,.30,.54,.23) }
            GradientStop { position: .51; color: Qt.rgba(.14,.24,.43,.16) }
            GradientStop { position: .83; color: Qt.rgba(.15,.26,.48,.20) }
            GradientStop { position: 1; color: Qt.rgba(.20,.34,.57,.31) }
        }
    }
    MediaDeckGlassFaceShape {
        topCut: glass.topCut; bottomCut: glass.bottomCut
        anchors.fill: parent
        fillGradient: LinearGradient {
            x1: 0; y1: 0; x2: glass.width; y2: 0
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
    MediaDeckGlassFaceShape {
        topCut: glass.topCut; bottomCut: glass.bottomCut
        id: faceEmission
        anchors.fill: parent
        visible: false
        fillGradient: LinearGradient {
            x1: 0; y1: 0; x2: 0; y2: glass.height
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
