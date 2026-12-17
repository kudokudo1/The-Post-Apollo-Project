import QtQuick

// A physical cut with directional inside walls, not an exterior shadow.
// The caller owns the footprint and draws track/ink/input above this item.
Item {
    id: recess
    required property var material
    property real corner: 2

    Rectangle {
        anchors.fill: parent
        radius: recess.corner
        color: recess.material.recess
        border.width: 1
        border.color: Qt.darker(recess.material.recess, 1.55)
    }
    Rectangle {
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 1 }
        height: Math.min(2, parent.height / 3)
        radius: Math.min(1, recess.corner)
        color: Qt.darker(recess.material.recess, 1.75)
    }
    Rectangle {
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom; margins: 1 }
        width: 1
        color: Qt.darker(recess.material.recess, 1.55)
    }
    Rectangle {
        anchors { right: parent.right; top: parent.top; bottom: parent.bottom; margins: 1 }
        width: 1
        color: Qt.darker(recess.material.recess, 1.35)
    }
    Rectangle {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 1 }
        height: 1
        radius: Math.min(1, recess.corner)
        color: Qt.rgba(recess.material.highlight.r, recess.material.highlight.g,
                       recess.material.highlight.b, 0.45)
    }
}
