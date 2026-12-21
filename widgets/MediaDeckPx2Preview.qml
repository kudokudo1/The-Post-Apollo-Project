import QtQuick
import "../components"

// The sequencer's physical first pass, with no clock, edits or audio engine.
Item {
    id: panel
    objectName: "mediaDeckPx2Face"
    required property var material
    readonly property var modes: ["STEP", "PAT", "SONG"]
    readonly property var tracks: ["1", "2", "3", "4"]
    property int selectedMode: 0
    property int selectedTrack: 0
    readonly property rect nativeMoveGrip: Qt.rect(badge.x,badge.y,badge.width,badge.height)

    MediaDeckAnodizedFace {
        anchors.fill: parent
        cornerCut: 9
    }

    ShelfEngravedText {
        id: badge
        x: 12; y: 5
        width: 48; height: 19
        text: "PX-2"
        pixelSize: 14
        ink: Colors.cyan
        recess: panel.material.recess
        highlight: panel.material.highlight
        luminousCut: true
    }
    Rectangle {
        x: 67; y: 14
        width: parent.width - x - 12; height: 1
        color: panel.material.highlight
        opacity: .38
    }

    component ControlBank: Item {
        id: bank
        required property bool modeBank
        required property var entries
        required property string title
        readonly property real labelWidth: 43
        readonly property real diameter: Math.min(26, (width - labelWidth - 7) / entries.length - 3)

        Rectangle {
            anchors.fill: parent
            radius: 5
            color: panel.material.base
            border.color: panel.material.edge
        }
        ShelfEngravedText {
            x: 6; width: bank.labelWidth - x
            anchors.verticalCenter: parent.verticalCenter
            height: 15
            text: bank.title
            pixelSize: 8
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
                    labelPixelSize: 7
                    labelMinimumPixelSize: 6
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
    ControlBank {
        x: 9; y: 28; width: parent.width - 18; height: 35
        modeBank: true; entries: panel.modes; title: "MODE"
    }
    ControlBank {
        x: 9; y: 68; width: parent.width - 18; height: 35
        modeBank: false; entries: panel.tracks; title: "TRACK"
    }
}
