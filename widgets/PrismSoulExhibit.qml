import QtQuick
import "../components"
import "../services/prism/SoulSC10J.js" as Motion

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
    function frameSource(index) {
        return "data:image/svg+xml;base64," + Qt.btoa(Motion.frame(index / frameCount));
    }
    Timer {
        interval: 33
        repeat: true
        running: exhibit.playing
        onTriggered: exhibit.frameIndex = (exhibit.frameIndex + 1) % exhibit.frameCount
    }
    SectionFrame {
        width: exhibit.width
        height: Math.max(56, exhibit.sampleHeight + 16)
        fillColor: Colors.black
        borderColor: Colors.cyan
        radius: 0
        inset: 8
        Image {
            objectName: "prismSoulSC10JSample"
            anchors.centerIn: parent
            height: exhibit.sampleHeight
            width: height * 88 / 112
            sourceSize.width: Math.ceil(width)
            sourceSize.height: Math.ceil(height)
            fillMode: Image.PreserveAspectFit
            cache: false
            asynchronous: false
            source: exhibit.frameSource(exhibit.frameIndex)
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
