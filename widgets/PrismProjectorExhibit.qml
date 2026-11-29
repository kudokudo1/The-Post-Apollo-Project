import QtQuick
import "../components"

// Native artwork inspection, not a semantic-formatting toggle or a theme editor.
Column {
    id: exhibit
    objectName: "prismProjectorExhibit"
    spacing: 8
    property int sampleSize: 96
    property bool glowEnabled: true
    readonly property var sizes: [24, 32, 48, 96, 160]
    readonly property real actualSize: Math.min(sampleSize, Math.max(0, width - 16))
    function selectSize(value) {
        if (sizes.indexOf(value) >= 0) sampleSize = value;
    }
    GohuText {
        width: parent.width
        text: "PROJECTOR // P42"
        color: Colors.orange
        font.bold: true
        font.pixelSize: 14
        wrapMode: Text.Wrap
    }
    SectionFrame {
        width: exhibit.width
        height: Math.max(56, exhibit.actualSize + 16)
        fillColor: Colors.black
        borderColor: Colors.cyan
        radius: 0
        inset: 8
        ProjectorArtwork {
            objectName: "prismProjectorSample"
            anchors.centerIn: parent
            width: exhibit.actualSize
            height: width
            beamGlowEnabled: exhibit.glowEnabled
            beamGlowRadius: 3
        }
    }
    GohuText {
        width: parent.width
        text: "DISPLAY SIZE // " + Math.round(exhibit.actualSize) + " px"
        color: Colors.white
        font.pixelSize: 11
        wrapMode: Text.Wrap
    }
    Flow {
        width: parent.width
        spacing: 4
        Repeater {
            model: exhibit.sizes
            delegate: ActionButton {
                required property int modelData
                width: Math.max(36, (exhibit.width - 16) / 5)
                height: 30
                label: String(modelData)
                labelPixelSize: 10
                contentPadding: 2
                accentColor: Colors.cyan
                selected: exhibit.sampleSize === modelData
                acceptedButtons: Qt.LeftButton
                keyboardActivationSignal: "leftClicked"
                Accessible.name: "Projector sample " + modelData + " pixels"
                onLeftClicked: exhibit.selectSize(modelData)
            }
        }
    }
    ActionButton {
        objectName: "prismProjectorGlowToggle"
        width: parent.width
        height: 30
        label: exhibit.glowEnabled ? "BEAM GLOW // ON" : "BEAM GLOW // OFF"
        accentColor: Colors.orange
        selected: exhibit.glowEnabled
        acceptedButtons: Qt.LeftButton
        keyboardActivationSignal: "leftClicked"
        Accessible.name: label
        onLeftClicked: exhibit.glowEnabled = !exhibit.glowEnabled
    }
    GohuText {
        width: parent.width
        text: "Native inspection: selected P42 geometry, shared palette and separate beam glow. These controls change only this preview."
        color: Colors.white
        font.pixelSize: 11
        wrapMode: Text.Wrap
    }
}
