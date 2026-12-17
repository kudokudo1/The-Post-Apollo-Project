import QtQuick
import QtQuick.Layouts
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
    function step(node, audio, master, delta) {
        if (!connected || !node || !node.ready || !audio || node.audio !== audio
                || (delta !== -5 && delta !== 5))
            return false;
        if (master ? node !== output : rows.indexOf(node) < 0)
            return false;
        const previous = audio.volume;
        if (!Number.isFinite(previous) || previous < 0)
            return false;
        // Leave existing boosted values intact until an explicit decrease.
        // No boost can be created by this control.
        const next = delta > 0 ? Math.min(1, previous + 0.05)
                               : Math.max(0, previous - 0.05);
        if (delta > 0 ? next <= previous : next >= previous)
            return false;
        audio.volume = next;
        return true;
    }

    component VolumeRow: RowLayout {
        id: line
        required property var node
        required property bool master
        readonly property var audio: pane.connected && node && node.ready ? node.audio : null
        readonly property string label: {
            if (master)
                return "PC OUTPUT // " + (node ? (node.nickname || node.description || node.name) : "NO DEFAULT OUTPUT");
            if (!node)
                return "Playback stream";
            const props = node.properties || {};
            const app = props["application.name"] || node.nickname || node.description || node.name || "Playback stream";
            return app + " // STREAM " + node.id;
        }
        spacing: 6
        GohuText {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            text: line.label
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Colors.white
        }
        GohuText {
            Layout.preferredWidth: 48
            horizontalAlignment: Text.AlignRight
            text: pane.displayVolume(line.audio)
            color: Colors.cyan
        }
        ActionButton {
            Layout.preferredWidth: 34
            Layout.preferredHeight: 26
            accentColor: Colors.cyan
            objectName: line.master ? "master-volume-down" : "stream-volume-down"
            label: "−"
            Accessible.name: "Decrease volume: " + line.label
            available: !!line.audio && Number.isFinite(line.audio.volume) && line.audio.volume > 0
            onLeftClicked: pane.step(line.node, line.audio, line.master, -5)
        }
        ActionButton {
            Layout.preferredWidth: 34
            Layout.preferredHeight: 26
            accentColor: Colors.cyan
            objectName: line.master ? "master-volume-up" : "stream-volume-up"
            label: "+"
            Accessible.name: "Increase volume: " + line.label
            available: !!line.audio && Number.isFinite(line.audio.volume) && line.audio.volume >= 0 && line.audio.volume < 1
            onLeftClicked: pane.step(line.node, line.audio, line.master, 5)
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8
        VolumeRow {
            Layout.fillWidth: true
            master: true
            node: pane.output
        }
        GohuText {
            Layout.fillWidth: true
            text: !pane.connected ? "AUDIO DISCONNECTED"
                  : pane.rows.length ? "APP PLAYBACK // LIVE STREAMS"
                  : "NO ACTIVE APP PLAYBACK"
            color: Colors.cyan
        }
        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            model: pane.rows
            delegate: VolumeRow {
                required property var modelData
                width: ListView.view.width
                master: false
                node: modelData
            }
        }
    }
}
