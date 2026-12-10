import QtQuick
import "../components"

// Local artwork inspection only. No desktop cursor or external process.
Column {
    id: exhibit
    objectName: "prismSoulExhibit"
    spacing: 8
    property bool animationEnabled: true
    property int frameIndex: 0
    readonly property int frameCount: 78
    readonly property real sampleHeight: Math.min(168, Math.max(0, width - 16) * 112 / 88)
    readonly property bool playing: visible && animationEnabled
    // The immutable vector atlas is decoded once per mounted exhibit.
    // Playback changes only its offset inside a one-cell clip.
    readonly property int atlasColumns: 13
    readonly property int atlasRows: 6
    readonly property bool atlasReady: atlas.status === Image.Ready
    readonly property bool playbackActive: playing && atlasReady
    Timer {
        interval: 33
        repeat: true
        running: exhibit.playbackActive
        onTriggered: exhibit.frameIndex = (exhibit.frameIndex + 1) % exhibit.frameCount
    }
    SectionFrame {
        width: exhibit.width
        height: Math.max(56, exhibit.sampleHeight + 16)
        fillColor: Colors.black
        borderColor: Colors.cyan
        radius: 0
        inset: 8
        Item {
            id: cell
            objectName: "prismSoulSC10JViewport"
            anchors.centerIn: parent
            height: exhibit.sampleHeight
            width: height * 88 / 112
            clip: true
            Image {
                id: atlas
                objectName: "prismSoulSC10JSample"
                width: cell.width * exhibit.atlasColumns
                height: cell.height * exhibit.atlasRows
                x: -(exhibit.frameIndex % exhibit.atlasColumns) * cell.width
                y: -Math.floor(exhibit.frameIndex / exhibit.atlasColumns) * cell.height
                sourceSize: Qt.size(1716, 1008)
                fillMode: Image.Stretch
                cache: false
                asynchronous: true
                source: Qt.resolvedUrl("../assets/prism/soul-sc10j-atlas.svg")
            }
        }
    }
    ActionButton {
        objectName: "prismSoulAnimationToggle"
        width: parent.width
        height: 30
        label: exhibit.animationEnabled ? "ANIMATION // ON" : "ANIMATION // OFF"
        accentColor: Colors.orange
        selected: exhibit.animationEnabled
        acceptedButtons: Qt.LeftButton
        keyboardActivationSignal: "leftClicked"
        Accessible.name: label
        onLeftClicked: exhibit.animationEnabled = !exhibit.animationEnabled
    }
    GohuText {
        width: parent.width
        text: "SC10J // 75% // DECEMBER 2026"
        color: Colors.white
        font.pixelSize: 11
        wrapMode: Text.Wrap
    }
}
