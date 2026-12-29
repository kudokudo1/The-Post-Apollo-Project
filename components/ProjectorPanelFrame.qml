import QtQuick

// Shared optical chassis for the three Projector-family workspaces.
// WindowPanelFrame still owns chrome presentation; each caller keeps its
// existing geometry, focus, pointer mask, close, and content.
WindowPanelFrame {
    id: frame
    borderWidth: 1
    borderVisible: false
    radius: 0
    glowVisible: false // no ordinary monochrome shadow behind the spectrum

    // Projector's existing fixed one-pixel line sits below its spectral
    // treatment, not above it like the ordinary SurfaceFrame border.
    Rectangle {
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
        objectName: "projectorFamilyOuterGlow"
        parent: frame
        anchors.fill: parent
        z: -1
        strength: 1.6
    }

    // Preserve the existing Projector inner edge and falloff. Its exterior
    // is handled by the dedicated rear layer, not a duplicate front wash.
    PrismBorderGlow {
        objectName: "projectorFamilyInnerGlow"
        parent: frame.contentItem
        anchors.fill: parent
        z: 3
        clip: true
    }

    managedDividerDecoration: Component {
        PrismBorderGlow {
            objectName: "projectorFamilyDividerGlow"
            anchors.fill: parent
            divider: true
        }
    }
}
