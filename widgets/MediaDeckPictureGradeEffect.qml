import QtQuick

// Shared post-process for one display picture. Use as an Item.layer.effect
// or with the video player's existing texture; never grade chassis controls.
ShaderEffect {
    property var source
    property vector3d grade: Qt.vector3d(0,0,0)
    fragmentShader: Qt.resolvedUrl("../assets/shaders/media-deck-picture-grade.frag.qsb")
}
