import QtQuick
import Quickshell.Services.Pipewire
import "../components"

Item {
    id: pane
    property bool monitoring: visible
    // Injectable only so a disposable fixture can exercise the live UI path.
    property var backend: Pipewire
    readonly property bool connected: monitoring && backend && backend.ready === true
    readonly property var rows: {
        const result = [];
        const nodes = connected && backend.nodes ? backend.nodes.values : [];
        for (let i = 0; i < nodes.length; ++i) {
            const node = nodes[i];
            if (node && node.type === PwNodeType.AudioOutStream && node.isStream)
                result.push(node);
        }
        return result;
    }
    readonly property var output: {
        const node = connected ? backend.defaultAudioSink : null;
        return node && !node.isStream && node.type === PwNodeType.AudioSink ? node : null;
    }

    PwObjectTracker {
        objects: pane.backend === Pipewire && pane.connected
                 ? (pane.output ? [pane.output].concat(pane.rows) : pane.rows) : []
    }

    function displayVolume(audio) {
        return audio && Number.isFinite(audio.volume) && audio.volume >= 0
            ? Math.round(audio.volume * 100) + "%" : "—";
    }
    function setPercent(node, audio, master, percent) {
        if (!connected || !node || !node.ready || !audio || node.audio !== audio
                || !Number.isFinite(percent) || percent < 0)
            return false;
        if (master ? node !== output : rows.indexOf(node) < 0)
            return false;
        const previous = audio.volume;
        const next = percent / 100;
        if (!Number.isFinite(previous) || previous < 0 || next > Math.max(1, previous)
                || next === previous)
            return false;
        audio.volume = next;
        return true;
    }

    readonly property int stripWidth: 112
    readonly property int stripGap: 8
    component VolumeStrip: Item {
        id: strip
        required property var node
        required property bool master
        width: pane.stripWidth
        readonly property var audio: pane.connected && node && node.ready ? node.audio : null
        readonly property string label: {
            if (master) return "PC OUTPUT";
            if (!node) return "Playback stream";
            const props = node.properties || {};
            return String(props["application.name"] || node.nickname || node.description || node.name || "Playback stream");
        }
        readonly property string detail:
            master ? (node ? String(node.nickname || node.description || node.name || "") : "NO DEFAULT")
                   : (node ? "STREAM " + node.id : "")
        property var gestureNode: null
        property var gestureAudio: null

        GohuText {
            id: icon
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            font.pixelSize: 22
            text: strip.master ? "🖥" : "♫"
            color: Colors.cyan
        }
        GohuText {
            id: stripLabel
            anchors.top: icon.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            horizontalAlignment: Text.AlignHCenter
            text: strip.label
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Colors.white
        }
        GohuText {
            id: detailText
            anchors.top: stripLabel.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            horizontalAlignment: Text.AlignHCenter
            text: strip.detail
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Colors.cyan
        }
        SelectorSlider {
            id: fader
            objectName: strip.master ? "master-volume-fader" : "stream-volume-fader"
            anchors.top: detailText.bottom
            anchors.topMargin: 5
            anchors.bottom: level.top
            anchors.bottomMargin: 5
            anchors.horizontalCenter: parent.horizontalCenter
            width: 39
            selectorProfile: "step"
            compactVerticalStep: true
            responsiveHardware: true
            enabledSlider: !!strip.audio && Number.isFinite(strip.audio.volume) && strip.audio.volume >= 0
            minimumValue: 0
            maximumValue: Math.max(100, Math.ceil(currentValue))
            currentValue: enabledSlider ? strip.audio.volume * 100 : 0
            valueStep: 1
            Accessible.name: strip.label + " " + strip.detail + " volume"
            onStepGestureActiveChanged: {
                strip.gestureNode = stepGestureActive ? strip.node : null;
                strip.gestureAudio = stepGestureActive ? strip.audio : null;
            }
            onValueRequested: percent => {
                if (stepGestureActive && (strip.gestureNode !== strip.node
                        || strip.gestureAudio !== strip.audio))
                    return;
                pane.setPercent(strip.node, strip.audio, strip.master, percent);
            }
        }
        GohuText {
            id: level
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            text: pane.displayVolume(strip.audio)
            color: Colors.cyan
        }
    }

    GohuText {
        id: status
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.margins: 12
        text: !pane.connected ? "AUDIO DISCONNECTED"
              : pane.rows.length ? "APP PLAYBACK // LIVE STREAMS"
              : "NO ACTIVE APP PLAYBACK"
        color: Colors.cyan
    }
    ListView {
        anchors.top: status.bottom
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 12
        objectName: "mixer-strip-list"
        clip: true
        orientation: ListView.Horizontal
        spacing: pane.stripGap
        model: [pane.output].concat(pane.rows)
        delegate: VolumeStrip {
            required property var modelData
            required property int index
            height: ListView.view.height
            master: index === 0
            node: modelData
        }
    }
}
