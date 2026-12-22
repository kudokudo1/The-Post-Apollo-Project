import QtQuick
import QtQuick.Controls

// Shared invisible handle for the actual engraved module name. The
// mount owns whether/how it can move; this item owns the hand and cue.
MouseArea {
    id: grip
    required property string moduleName
    property bool attached: true

    property bool rightClickTucks: false

    acceptedButtons: Qt.LeftButton | (rightClickTucks ? Qt.RightButton : Qt.NoButton)
    hoverEnabled: enabled
    preventStealing: true
    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
    Accessible.name: "Move " + moduleName + " by its name"
    Accessible.description: attached ? "Drag the nameplate. The rail stays attached."
                                     : rightClickTucks ? "Drag to move. Right-click to tuck into Hi-Fi."
                                                        : "Drag the nameplate to move the window."
    ToolTip.visible: enabled && containsMouse && !pressed
    ToolTip.delay: 650
    ToolTip.text: rightClickTucks ? "Drag to move " + moduleName + " · Right-click to tuck"
                                 : "Drag " + moduleName + " by its name"
}
