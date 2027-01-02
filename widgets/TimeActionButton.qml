import QtQuick
import "../components"

// Local Clock action recipe: preserve the shared ActionButton behavior while
// giving TIME controls white identity, SYNC yellow, and CANCEL red. A selected
// timezone is visibly "open": yellow center plus magenta lettering/halo.
ActionButton {
    id: timeAction

    property bool compactPerimeter: false
    property bool resetArtwork: false
    // Exact center display-offset reset, not an ordinary cancel or host resync.
    property bool calibrationResetFace: false
    showLabel: !resetArtwork && label.length>0
    contentGlowSource: resetArtwork ? null : labelItem
    Accessible.name: label
    Loader {
        anchors.fill:parent
        active:timeAction.resetArtwork
        sourceComponent:ResetActionContent {
            activationTarget: timeAction
            activationMode: "action"
            caption: timeAction.label
            repeatLifecycle: timeAction.repeatLifecycle
            failureInk: timeAction.hovered || timeAction.pressed || timeAction.effectiveSelected
                ? timeAction.foregroundColor : Colors.red
            captionPixelSize:timeAction.labelPixelSize
            ink:timeAction.foregroundColor
            glowEnabled:timeAction.available && timeAction.enabled && timeAction.contentGlowEnabled && !timeAction.pressed
            showToolTip:timeAction.hovered && !timeAction.pressed
            tooltipText:timeAction.Accessible.name
        }
    }
    property string actionRole: "time" // time | sync | cancel
    readonly property color roleColor:
        actionRole === "sync" ? Colors.yellow
        : actionRole === "cancel" ? Colors.red : Colors.white

    destructive: actionRole === "cancel"
    accentColor: roleColor
    trackLabelGlowLocally: true
    idleFillColor: Colors.black
    hoverFillColor: calibrationResetFace ? Colors.yellow : Colors.black
    pressedFillColor: calibrationResetFace ? destructiveColor : Colors.black
    selectedFillColor: Colors.yellow
    keyboardSelectedFillColor: selectedFillColor

    idleForegroundColor: roleColor
    hoverForegroundColor: roleColor
    pressedForegroundColor: calibrationResetFace ? Colors.black : roleColor
    selectedForegroundColor: Colors.magenta
    keyboardSelectedForegroundColor: Colors.magenta

    idleBorderColor: roleColor
    hoverBorderColor: roleColor
    pressedBorderColor: calibrationResetFace ? Colors.black : roleColor
    selectedBorderColor: Colors.magenta
    keyboardSelectedBorderColor: Colors.magenta

    idleContentGlowColor: roleColor
    hoverContentGlowColor: roleColor
    pressedContentGlowColor: roleColor
    selectedContentGlowColor: Colors.magenta
    keyboardSelectedContentGlowColor: Colors.magenta

    idleSoftGlowColor: roleColor
    hoverSoftGlowColor: roleColor
    pressedSoftGlowColor: roleColor
    selectedSoftGlowColor: Colors.magenta
    keyboardSelectedSoftGlowColor: Colors.magenta

    washSafePerimeter: compactPerimeter || normalFace || (!redActionFace && !wideGlowEnabled)
    wideGlowEnabled: !compactPerimeter
    idleWideGlowColor: roleColor
    hoverWideGlowColor: roleColor
    pressedWideGlowColor: roleColor
    selectedWideGlowColor: Colors.magenta
    keyboardSelectedWideGlowColor: Colors.magenta
    wideGlowIdleOpacity: 0.04
    wideGlowHoverOpacity: 0.08
    wideGlowSelectedOpacity: 0.14
}
