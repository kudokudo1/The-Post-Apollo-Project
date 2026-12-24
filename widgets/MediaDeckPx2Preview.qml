import QtQuick
import "MediaDeckInstrumentShape.js" as InstrumentShape

// PX-2 starts from the real PX-1 instrument, not a second hand-drawn panel.
// Match the painted case width while leaving shared keybed geometry alone.
Item {
    id: panel
    objectName: "mediaDeckPx2Face"
    required property var material
    required property var capCustody
    property var lighting
    property alias sideLeverDown: instrument.sideLeverDown
    readonly property alias sideTabInput: instrument.sideTabInput
    readonly property alias nativeMoveGrip: instrument.nativeMoveGrip
    readonly property real sideTabOverhang: instrument.sideTabOverhang-instrument.chassisExtension
    MediaDeckKeyboardPreview {
        id: instrument
        capCustody: panel.capCustody
        modelMark: "PX//2"
        sequencerLayout: true
        material: panel.material
        lighting: panel.lighting
        width: panel.width*InstrumentShape.deckWidth/InstrumentShape.caseWidth
        height: panel.height
    }
}
