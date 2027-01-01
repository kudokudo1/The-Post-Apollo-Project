import QtQuick

// Display-only post-composite transform. Source is the actual viewport artwork
// layer, not the archive, export, sampler, selection overlay or checkerboard.
ShaderEffect {
    property var source
    property var lut
    fragmentShader: Qt.resolvedUrl("../assets/shaders/soul-color-proof.frag.qsb")
}
