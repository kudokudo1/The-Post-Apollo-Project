import QtQuick
import QtQuick.Controls

// Shared invisible handle for the actual engraved module name. The
// mount owns whether/how it can move; this item owns the hand and cue.
MouseArea {
    id: grip
    required property string moduleName
    property bool attached: true

    acceptedButtons: Qt.LeftButton
    hoverEnabled: enabled
    preventStealing: true
    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
    Accessible.name: "Move " + moduleName + " by its name"
    Accessible.description: attached ? "Drag the nameplate. The rail stays attached."
                                     : "Drag the nameplate to move the window."
    ToolTip.visible: enabled && containsMouse && !pressed
    ToolTip.delay: 650
    ToolTip.text: "Drag " + moduleName + " by its name"
}
