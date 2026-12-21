import QtQuick
import "../components"
import "MediaDeckInstrumentShape.js" as InstrumentShape

// The sequencer's physical first pass, with no clock, edits or audio engine.
Item {
    id: panel
    objectName: "mediaDeckPx2Face"
    required property var material
    readonly property var modes: ["STEP", "PAT", "SONG"]
    readonly property var tracks: ["1", "2", "3", "4"]
    property int selectedMode: 0
    property int selectedTrack: 0
    readonly property rect nativeMoveGrip: Qt.rect(badge.x * face.scale, badge.y * face.scale,
        badge.width * face.scale, badge.height * face.scale)
    Item {
        id: face
        width: InstrumentShape.caseWidth
        height: InstrumentShape.caseDepth
        scale: panel.width / width
        transformOrigin: Item.TopLeft
        MediaDeckAnodizedFace {
            objectName: "mediaDeckPx2LowerChassisPlate"
            anchors.fill: parent
            cornerCut: InstrumentShape.corner
        }
        ShelfEngravedText {
            id: badge
            x: 24; y: 17; width: 116; height: 33
            text: "PX//2"
            pixelSize: 22
            ink: Colors.cyan
            recess: panel.material.recess
            highlight: panel.material.highlight
            luminousCut: true
        }
        // Reserved chassis room; no simulated step pads or sequencer.
        Rectangle {
            x: 24; y: 65; width: face.width - 48; height: face.height - y - 19
            radius: 8
            color: panel.material.recess
            border.color: panel.material.edge
        }
        Rectangle {
            x: 458; y: 76; width: face.width - x - 36; height: face.height - y - 30
            radius: 6
            color: panel.material.base
            border.color: Qt.alpha(panel.material.highlight, .24)
        }
        ControlBank {
            x: 39; y: 80; width: 397; height: 94
            modeBank: true; entries: panel.modes; title: "MODE"
        }
        ControlBank {
            x: 39; y: 181; width: 397; height: 94
            modeBank: false; entries: panel.tracks; title: "TRACK"
        }
    }
    component ControlBank: Item {
        id: bank
        required property bool modeBank
        required property var entries
        required property string title
        readonly property real labelWidth: 80
        readonly property real diameter: Math.min(62, (width - labelWidth - 14) / entries.length - 8)

        Rectangle {
            anchors.fill: parent
            radius: 5
            color: panel.material.base
            border.color: panel.material.edge
        }
        ShelfEngravedText {
            x: 14; width: bank.labelWidth - x
            anchors.verticalCenter: parent.verticalCenter
            height: 30
            text: bank.title
            pixelSize: 17
            ink: bank.modeBank ? Colors.cyan : Colors.orange
            recess: panel.material.recess
            highlight: panel.material.highlight
        }
        Item {
            x: bank.labelWidth
            width: bank.width - x - 7
            height: parent.height
            Repeater {
                model: bank.entries
                ActionButton {
                    id: key
                    required property int index
                    required property string modelData
                    objectName: "mediaDeckPx2" + (bank.modeBank ? "Mode" : "Track") + index
                    x: (index + .5) * parent.width / bank.entries.length - width / 2
                    y: (parent.height - height) / 2
                    width: bank.diameter; height: width
                    circularMoldedFace: true
                    shadeRoundMoldedFace: true
                    matchMoldedHitShape: true
                    moldedInkStates: true
                    plasticMaterial: panel.material
                    accentColor: bank.modeBank ? Colors.cyan : Colors.orange
                    label: modelData
                    labelPixelSize: 17
                    labelMinimumPixelSize: 13
                    contentPadding: 0
                    acceptedButtons: Qt.LeftButton
                    selected: index === (bank.modeBank ? panel.selectedMode : panel.selectedTrack)
                    activeFocusOnTab: true
                    Accessible.role: Accessible.RadioButton
                    Accessible.checked: selected
                    Accessible.name: (bank.modeBank ? "PX-2 mode " : "PX-2 track ") + modelData
                    function choose() {
                        if (bank.modeBank) panel.selectedMode = index;
                        else panel.selectedTrack = index;
                    }
                    Accessible.onPressAction: choose()
                    Keys.onReturnPressed: event => { if (!event.isAutoRepeat) key.choose(); }
                    Keys.onSpacePressed: event => { if (!event.isAutoRepeat) key.choose(); }
                    onTriggered: choose()
                }
            }
        }
    }
}
