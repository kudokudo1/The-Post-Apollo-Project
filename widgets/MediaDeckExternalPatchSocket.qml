import QtQuick
import "MediaDeckJackDimensions.js" as JackDimensions

// A foreign widget publishes its painted collar in shared output coordinates.
// The registry, not the widget, owns fit, compatibility and foreign claims.
QtObject {
    required property string socketId
    required property point anchor
    required property point paintedLip
    property bool paintedCollar: false
    required property bool available
    property string homePlug: ""
    property string occupant: ""
    property string role: "out"
    property real angle: -90
    property bool speakerClear: true
    property bool layoutPassive: false
    readonly property var row: ({
        id: socketId, connector: "analog", home: homePlug, point: anchor, jointPoint: paintedLip,
        paintedCollar: available && paintedCollar,
        angle, role, previewOutset: JackDimensions.mountedPreviewOutset, speakerClear, layoutPassive, visible: available, occupant
    })
}
