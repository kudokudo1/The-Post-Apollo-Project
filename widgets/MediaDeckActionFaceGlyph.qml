import QtQuick
import "../components"

// An engraved legend inside ActionButton: the original cap owns all input,
// accessibility, state inks, and the molded displacement.
MediaTransportGlyph {
    id: mark
    required property ActionButton cap
    width: Math.min(cap.width, cap.height) * .60
    height: width
    anchors.centerIn: parent
    ink: cap.foregroundColor
    engravedCut: cap.moldedMaterialLocked
        ? Qt.darker(cap.plasticMaterial.recess, 1.30) : "transparent"
    engravedLip: cap.moldedMaterialLocked
        ? Qt.alpha(cap.plasticMaterial.highlight, cap.available ? .58 : .86) : "transparent"
    engravedDepth: .75
    engravedLeftDepth: .35
    visible: cap.visible
    Accessible.ignored: true
}
