import QtQuick
import "../../components"
import "StationSubjectNavigationPolicy.js" as SubjectRoutes

// M1 separate subject rail: WeatherStationW retains its canonical one
// legacy Main Mode delegate. This component is visible in index mode only.
Column {
    id: subjectRail
    property var navigator: null
    spacing: 6
    property Item toolsButton: null
    readonly property real toolsBottom: toolsButton ? y + toolsButton.y + toolsButton.height : -1

    Repeater {
        // HOME is a W1 workspace, not a seventh M0 deep subject node.
        // Render it on the INDEX rail without changing SubjectRoutes.SUBJECTS.
        model: [{id:"home",label:"HOME"}].concat(SubjectRoutes.SUBJECTS)
        delegate: ModeButton {
            id: familyButton
            required property var modelData
            Component.onCompleted: if (modelData.id === "tools") subjectRail.toolsButton = familyButton
            width: subjectRail.width
            height: 48
            textOnly: true
            horizontalContent: true
            magickArtwork:modelData.id==="magick"
            magickArtworkAnimationAllowed:!subjectRail.parent||subjectRail.y+y+height>0&&subjectRail.y+y<subjectRail.parent.height
            labelFontSize: 17
            bordered: false
            selected: subjectRail.navigator
                      && subjectRail.navigator.currentRoute
                      && subjectRail.navigator.currentRoute.subject
                         === modelData.id
            labelText: modelData.label
            onTriggered: {
                if (subjectRail.navigator)
                    subjectRail.navigator.selectSubject(modelData.id);
            }
        }
    }
}
