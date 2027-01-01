import QtQuick
import "../../components"
import "StationWorkspaceNavigationPolicy.js" as Workspace

// W1r // AppControl-style main family buttons in the original 160px
// Station left rail. Routes belong to StationSubjectNavigator, not here.
Column {
    id: familyRail
    property var navigator: null
    spacing: 6
    property Item toolsButton: null
    readonly property real toolsBottom: toolsButton ? y + toolsButton.y + toolsButton.height : -1

    Repeater {
        model: Workspace.FAMILIES
        delegate: ModeButton {
            id: familyButton
            required property var modelData
            Component.onCompleted: if (modelData.id === "tools") familyRail.toolsButton = familyButton
            width: familyRail.width
            height: 48
            textOnly: true
            horizontalContent: true
            magickArtwork:modelData.id==="magick"
            magickArtworkAnimationAllowed:!familyRail.parent||familyRail.y+y+height>0&&familyRail.y+y<familyRail.parent.height
            bordered: false
            labelFontSize: 17
            labelText: modelData.label
            selected: familyRail.navigator
                      && Workspace.familyFor(familyRail.navigator.currentPath)
                         === modelData.id
            onTriggered: {
                if (familyRail.navigator)
                    familyRail.navigator.chooseFamily(modelData.id);
            }
        }
    }
}
