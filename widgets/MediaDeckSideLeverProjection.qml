import QtQuick

// A side-wall hinge: the root edge (local x = 0) stays at exactly the
// same coordinates. Swinging the cap out of plane shortens its reach;
// depth is projected downward so only the free end appears to dip.
Matrix4x4 {
    property bool down: false
    property real angle: down ? 36 : 0
    readonly property real radians: angle * Math.PI / 180
    readonly property real dip: Math.sin(radians)
    Behavior on angle { NumberAnimation { duration: 125; easing.type: Easing.OutCubic } }
    matrix: Qt.matrix4x4(Math.cos(radians), 0, 0, 0,
                         .62 * dip, 1, 0, 0,
                         0, 0, 1, 0,
                         0, 0, 0, 1)
}
