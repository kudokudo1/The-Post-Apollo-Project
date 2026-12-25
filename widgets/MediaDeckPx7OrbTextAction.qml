import QtQuick
import "../components"

MouseArea {
    id: action
    required property string label
    property bool available: true
    property var orbSurface: null
    transform: MediaDeckPx7OrbSurfaceTransform { id: actionProjection; targetItem:action; surface:action.orbSurface }
    opacity: actionProjection.surfaceOpacity
    function orbContains(point) { return actionProjection.contains(point); }
    containmentMask: QtObject { function contains(point: point): bool { return action.orbContains(point); } }
    signal triggered()
    enabled: available && actionProjection.projected
    hoverEnabled: enabled
    acceptedButtons: Qt.LeftButton
    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    activeFocusOnTab: enabled
    Accessible.role: Accessible.Button
    Accessible.name: label
    Accessible.onPressAction: if (enabled) triggered()
    Keys.onSpacePressed: if (enabled) triggered()
    Keys.onReturnPressed: if (enabled) triggered()
    onClicked: triggered()
    MediaDeckPx7OrbCurvedText {
        id: ink
        surfaceProjection:actionProjection
        anchors.fill: parent
        text: action.label
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
        font.pixelSize: Math.max(6,Math.min(9,Math.floor(height*.69)))
        font.weight: Font.DemiBold
        color: !action.available ? "#897899" : action.pressed ? Colors.magenta
            : action.containsMouse || action.activeFocus ? Colors.orange : Colors.cyan
    }
    TextHashGlow {
        safeSource: action.visible && action.available ? ink : null
        foregroundColor: ink.color
    }
}
