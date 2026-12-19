import QtQuick
import "../components"

ActionButton {
    id: muteKey
    property var target: null
    property bool muted: false
    property bool shownMuted: muted
    property bool canMute: false
    property color muteKeyPlastic: Colors.black
    property var volumeActionPlastic: null
    property string targetLabel: "selected stream"
    signal toggleRequested(var requestedTarget, bool previousMuted)
    width: 31
    height: width
    idleFillColor: muteKey.muteKeyPlastic
    idleBorderColor: available ? muteKey.stateInk : muteKey.volumeActionPlastic?.edge ?? Colors.dark
    hoverBorderColor: idleBorderColor
    pressedBorderColor: available ? previewInk : idleBorderColor
    keyboardSelectedBorderColor: idleBorderColor
    plasticMaterial: muteKey.volumeActionPlastic ? ({
        base: idleFillColor, edge: idleBorderColor,
        highlight: muteKey.volumeActionPlastic.highlight, recess: muteKey.volumeActionPlastic.recess
    }) : null
    raisedUnavailableMoldedCap: true
    moldedInkStates: !!plasticMaterial
    circularMoldedFace: true
    shadeRoundMoldedFace: true
    roundMoldedRimGlow: true
    roundMoldedOuterGlowColor: muteFeedback.actualInk
    hideMoldedBottomShadow: true
    deepRoundMoldedSocket: true
    matchMoldedHitShape: true
    moldedStateGlowUsesConfiguredColors: true
    MediaDeckMuteFeedback { id: muteFeedback; muted: muteKey.muted; shownMuted: muteKey.shownMuted }
    readonly property color stateInk: muteFeedback.stateInk
    readonly property color previewInk: muteFeedback.previewInk
    property var pressedTicket: null
    property bool pressedMuted: false
    idleContentGlowColor: stateInk
    hoverContentGlowColor: stateInk
    keyboardSelectedContentGlowColor: stateInk
    // Preview the state the selected stream will enter on release.
    pressedContentGlowColor: previewInk
    selectedContentGlowColor: stateInk
    contentGlowSource: hushGlyph
    trackCustomGlowLocally: true
    idleForegroundColor: stateInk
    hoverFillColor: idleFillColor
    pressedFillColor: idleFillColor
    selectedFillColor: idleFillColor
    selectedBorderColor: idleBorderColor
    available: visible && !!target
    interactive: available && muteKey.canMute
    selected: available && shownMuted
    showLabel: false
    Accessible.role: Accessible.Button
    Accessible.name: (muted ? "Unmute " : "Mute ") + targetLabel
    Accessible.description: "Changes only this playback stream"
    onPressedChanged: if (pressed) {
        pressedTicket = target;
        pressedMuted = muted;
    }
    onLeftClicked: {
        const ticket = pressedTicket;
        pressedTicket = null;
        if (interactive && ticket && ticket === target && pressedMuted === muted)
            toggleRequested(ticket, pressedMuted);
    }
    MediaTransportGlyph {
        id: hushGlyph
        objectName: "mediaDeckHushMuteArtwork"
        anchors.centerIn: parent
        width: Math.min(muteKey.artworkFaceWidth, muteKey.artworkFaceHeight)
        height: width
        symbol: "hush"
        ink: !muteKey.available || muteKey.pressed ? Colors.black : muteKey.stateInk
        engravedCut: muteKey.volumeActionPlastic?.recess ?? Colors.dark
        engravedLip: Qt.alpha(muteKey.volumeActionPlastic?.highlight ?? Colors.white, 0.45)
        engravedDepth: 0.45
        engravedLeftDepth: 0.30
    }
}
