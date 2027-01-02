import QtQuick
import "../../components"

// The face is a tank, not a guessed completion percentage. State and elapsed
// progress are supplied by the owner; only verified completion fills green.
ActionButton {
    id: root
    property string phase: "PREPARE"
    property string caption: phase
    property real progress: 0
    property color stateColor: phase === "PREPARE" ? Colors.white
        : phase === "CALIBRATING" ? Colors.yellow
        : phase === "READY" ? Colors.orange
        : phase === "RECORDING" ? Colors.green
        : phase === "COMPLETE" ? Colors.omnitrix : Colors.red
    height: 34
    // Intentional special-button wash follows AngelActionButton's opaque
    // 24% semantic tint, not an accidental full-rectangle shadow.
    readonly property bool preparationFace: phase === "PREPARE" || phase === "RETRY"
    readonly property real washStrength: 0.24
    readonly property color steadyWashColor: Qt.rgba(
        Colors.black.r*(1-washStrength)+stateColor.r*washStrength,
        Colors.black.g*(1-washStrength)+stateColor.g*washStrength,
        Colors.black.b*(1-washStrength)+stateColor.b*washStrength,1)
    softGlowEnabled: !preparationFace
    wideGlowEnabled: !preparationFace && redActionFace
    washSafePerimeter: preparationFace || (!redActionFace && !wideGlowEnabled)
    accentColor: stateColor
    showLabel: false
    acceptedButtons: Qt.LeftButton
    Accessible.name: caption
    Accessible.role: Accessible.Button
    Accessible.onPressAction: if (interactive) leftClicked(null)
    readonly property bool retryArtwork: phase === "RETRY" && progress <= 0
        && width >= captionText.implicitWidth + Math.min(24,height-4) + 8
    contentGlowSource: retryArtwork ? null : captionText
    Loader {
        anchors.fill:parent
        active:root.retryArtwork
        sourceComponent:ResetActionContent {
            activationTarget: root
            activationMode: "action"
            caption:root.caption
            captionPixelSize:11
            ink:captionText.color
            glowEnabled:root.interactive && root.available && !root.pressed
        }
    }
    contentGlowEnabled: !pressed
    idleFillColor: preparationFace ? steadyWashColor : Colors.dark
    GohuText {
        id: captionText
        visible:!root.retryArtwork
        anchors.fill: parent
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        font.pixelSize: 11
        color: root.pressed ? Colors.black : root.hovered ? Colors.orange : root.stateColor
        text: root.caption
        elide: Text.ElideRight
    }
    Rectangle {
        x: 1; y: 1
        height: Math.max(0, parent.height-2)
        width: Math.max(0,parent.width-2)*Math.max(0,Math.min(1,root.progress))
        color: root.stateColor
        visible: !root.pressed && width > 0
        clip: true
        GohuText {
            x: -1; y: -1
            width: root.width
            height: root.height
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            font.pixelSize: 11
            color: Colors.black
            text: root.caption
            elide: Text.ElideRight
        }
    }
}
