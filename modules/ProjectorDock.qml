import QtQuick
import "../components"
import "../services/hologram/LoadoutCapture.js" as Loadout

// PROJECTOR // Shared bottom-left dock artwork, immediately beside Tomograph.
// The button follows ordinary dock open/close behavior. The window owns
// its panel frame, resizing and close controls; the contextual dictionary
// remains empty until operator-authored meanings are available.
Item {
    id: projectorDock
    objectName: "projectorDock"
    property bool menuOpen: false
    property alias artworkSource: projectorButton.alternateArtworkSource
    property alias artworkGlowSource: projectorButton.alternateArtworkGlowSource
    property alias artworkInset: projectorButton.alternateArtworkInset
    property alias buttonObjectName: projectorButton.objectName
    property alias entryAccessibleName: projectorButton.entryAccessibleName
    property alias buttonInteractive: projectorButton.interactive
    property alias rearGlowObjectName: rearGlow.objectName
    property alias frontGlowObjectName: frontGlow.objectName
    property string entryDescription: "Open the Post Apollo Projector menu"
    // Expose the button's actual border identity to the associated widget.
    readonly property color projectorBorderColor: projectorButton.idleBorderColor
    signal toggleRequested()

    width: 70
    height: 70
    readonly property alias buttonItem: projectorButton

    // Actual stable state recipes, not transient hover/open/music playback.
    readonly property var rearOpacities:({idle:.40,hover:.50,press:.60,selected:.86})
    readonly property var frontOpacities:({idle:.70,hover:.80,press:.90,selected:1.0})
    function captureLoadoutModule(){
        return {kind:"projector-dock",artworkInset:projectorButton.alternateArtworkInset,
            beamEnabled:projectorButton.beamGlowEnabled,beamRadius:projectorButton.beamGlowRadius,
            contentGlowEnabled:projectorButton.contentGlowEnabled,
            softGlowEnabled:projectorButton.softGlowEnabled,wideGlowEnabled:projectorButton.wideGlowEnabled,
            perimeterGlowEnabled:projectorButton.perimeterGlowEnabled,
            rearStrength:rearGlow.strength,frontStrength:frontGlow.strength,
            rearOpacities:rearOpacities,frontOpacities:frontOpacities,
            paint:["idle","hover","pressed","selected"].map(state=>({fill:Loadout.color(projectorButton[state+"FillColor"]),
                ink:Loadout.color(projectorButton[state+"ForegroundColor"]),
                border:Loadout.color(projectorButton[state+"BorderColor"]),width:projectorButton[state+"BorderWidth"]}))};
    }

    ProjectorButton {
        id: projectorButton
        objectName: "postApolloProjectorButton"
        x: 10
        y: 10
        width: 50
        height: 50
        selected: projectorDock.menuOpen
        // Keep the native line and artwork; spectral light is dock-local.
        idleBorderColor: Colors.white
        softGlowEnabled: false
        wideGlowEnabled: false
        perimeterGlowEnabled: false
        Accessible.description: projectorDock.entryDescription
        onLeftClicked: projectorDock.toggleRequested()
    }

    // Reuse the menu's spectral stops and orientation. Rear light is
    // occluded by the opaque button; the tight front light tints its edge.
    // State changes only change opacity, not the cached spectrum raster.
    PrismBorderGlow {
        id: rearGlow
        objectName: "projectorDockSpectralRear"
        anchors.fill: projectorButton
        z: -2
        rearDock: true
        opacity: projectorDock.menuOpen ? projectorDock.rearOpacities.selected : projectorButton.pressed
            ? projectorDock.rearOpacities.press : projectorButton.hovered ? projectorDock.rearOpacities.hover : projectorDock.rearOpacities.idle
    }

    PrismBorderGlow {
        id: frontGlow
        objectName: "projectorDockSpectralFront"
        anchors.fill: projectorButton
        z: 3
        compact: true
        opacity: projectorDock.menuOpen ? projectorDock.frontOpacities.selected : projectorButton.pressed
            ? projectorDock.frontOpacities.press : projectorButton.hovered ? projectorDock.frontOpacities.hover : projectorDock.frontOpacities.idle
    }
}
