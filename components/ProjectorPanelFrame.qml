import QtQuick
import "../services/hologram/LoadoutCapture.js" as Loadout

// Shared optical chassis for the three Projector-family workspaces.
// WindowPanelFrame still owns chrome presentation; each caller keeps its
// existing geometry, focus, pointer mask, close, and content.
WindowPanelFrame {
    id: frame
    borderWidth: 1
    borderVisible: false
    radius: 0
    property bool flameSpectrum:false
    property real outerSpectralStrength:1.6
    property real innerSpectralStrength:1.0
    property bool innerSpectralClip:true
    glowVisible: false // no ordinary monochrome shadow behind the spectrum

    // Projector's existing fixed one-pixel line sits below its spectral
    // treatment, not above it like the ordinary SurfaceFrame border.
    Rectangle {
        id: opticalBorder
        objectName: "projectorFamilyBorder"
        parent: frame.contentItem
        anchors.fill: parent
        color: "transparent"
        border.width: frame.borderWidth
        border.color: frame.borderColor
        z: -1
    }

    // Independent outside light is behind the actual frame/fill. This is
    // never clipped by a workspace's clipped body or tinted by artwork state.
    PrismBorderGlow {
        id:outerGlow
        objectName: "projectorFamilyOuterGlow"
        flameMode:frame.flameSpectrum
        parent: frame
        anchors.fill: parent
        z: -1
        strength:frame.outerSpectralStrength
    }

    // Preserve the existing Projector inner edge and falloff. Its exterior
    // is handled by the dedicated rear layer, not a duplicate front wash.
    PrismBorderGlow {
        id:innerGlow
        objectName: "projectorFamilyInnerGlow"
        flameMode:frame.flameSpectrum
        parent: frame.contentItem
        anchors.fill: parent
        z: 3
        strength:frame.innerSpectralStrength
        clip:frame.innerSpectralClip
    }

    loadoutOpticalReader:()=>({borderColor:Loadout.color(opticalBorder.border.color),borderWidth:opticalBorder.border.width,
        outerStrength:outerGlow.strength,innerStrength:innerGlow.strength,innerClip:innerGlow.clip})

    managedDividerDecoration: Component {
        PrismBorderGlow {
            objectName: "projectorFamilyDividerGlow"
            flameMode:frame.flameSpectrum
            anchors.fill: parent
            divider: true
        }
    }
}
