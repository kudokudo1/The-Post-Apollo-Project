import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import "../components"
import "ApolloMixerAppIdentity.js" as AppIdentity
import "ApolloMixerSourcesPolicy.js" as Sources

Item {
    id: pane
    property bool monitoring: visible
    // Injectable only so a disposable fixture can exercise the live UI path.
    property var backend: Pipewire
    property var desktopApps: DesktopEntries.applications.values
    function appIdentity(node) {
        return AppIdentity.resolve(node ? node.properties : null, desktopApps);
    }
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

    property string sourceSettingsPath: backend === Pipewire
        ? Quickshell.dataDir + "/apollo-mixer-sources.json" : ""
    property bool sourceSettingsReady: !sourceSettingsPath
    property var sourceState: []
    readonly property var observedSources: {
        const channels = new Map();
        for (const node of rows) {
            const identity = appIdentity(node);
            if (!identity.key) continue;
            const known = channels.get(identity.key);
            if (known) known.liveCount++;
            else channels.set(identity.key, {
                key: identity.key, label: identity.label, icon: identity.icon, liveCount: 1
            });
        }
        return Array.from(channels.values());
    }
    readonly property var sourceRows: Sources.rows(sourceState, observedSources)
    readonly property var stripRows: {
        const channels = [{node: output, retained: null}];
        const hidden = new Set(sourceRows.filter(source => source.mode === "hide").map(source => source.key));
        for (const node of rows) {
            if (!hidden.has(appIdentity(node).key))
                channels.push({node: node, retained: null});
        }
        for (const source of sourceRows) {
            if (source.mode === "pin" && source.liveCount === 0)
                channels.push({node: null, retained: source});
        }
        return channels;
    }

    function persistSources(next) {
        if (!sourceSettingsReady || JSON.stringify(sourceState) === JSON.stringify(next))
            return;
        sourceState = next;
        if (sourceSettingsPath)
            sourceFile.setText(JSON.stringify({version: 1, entries: next}) + "\n");
    }
    function learnSources() {
        if (monitoring && sourceSettingsReady)
            persistSources(Sources.reconcile(sourceState, observedSources));
    }
    onObservedSourcesChanged: learnSources()
    onSourceSettingsReadyChanged: learnSources()

    FileView {
        id: sourceFile
        path: pane.sourceSettingsPath
        watchChanges: false
        preload: !!pane.sourceSettingsPath
        atomicWrites: true
        blockWrites: true
        printErrors: false
        onLoaded: {
            try {
                const record = JSON.parse(text());
                if (record && record.version === 1 && Array.isArray(record.entries)) {
                    pane.sourceState = Sources.stored(record.entries);
                    pane.sourceSettingsReady = true;
                }
            } catch (_) {
                // A malformed/newer preference file is not safe to overwrite.
            }
        }
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                pane.sourceSettingsReady = true;
        }
        onSaveFailed: console.warn("Apollo Mixer sources could not be saved")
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
        if (!master && Sources.modeFor(sourceState, appIdentity(node).key) === "hide")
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
        required property var retained
        width: pane.stripWidth
        readonly property var audio: pane.connected && node && node.ready ? node.audio : null
        readonly property var identity: master ? null : (retained || pane.appIdentity(node))
        readonly property string label: master ? "PC OUTPUT" : identity.label
        readonly property string iconSource: !master && identity.icon
            ? Quickshell.iconPath(identity.icon, true) : ""
        readonly property string detail:
            master ? (node ? String(node.nickname || node.description || node.name || "") : "NO DEFAULT")
                   : (retained ? "NOT CONNECTED" : node ? "STREAM " + node.id : "")
        property var gestureNode: null
        property var gestureAudio: null

        Item {
            id: icon
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            width: 30
            height: 28
            Image {
                id: appIcon
                anchors.centerIn: parent
                width: 24
                height: 24
                source: strip.iconSource
                fillMode: Image.PreserveAspectFit
            }
            GohuText {
                anchors.centerIn: parent
                visible: appIcon.status !== Image.Ready
                font.pixelSize: 22
                text: strip.master ? "🖥" : "♫"
                color: Colors.cyan
            }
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
        anchors.bottom: sources.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 12
        objectName: "mixer-strip-list"
        clip: true
        orientation: ListView.Horizontal
        spacing: pane.stripGap
        model: pane.stripRows
        delegate: VolumeStrip {
            required property var modelData
            required property int index
            height: ListView.view.height
            master: index === 0
            node: modelData.node
            retained: modelData.retained
        }
    }
    ApolloMixerSourcePicker {
        id: sources
        objectName: "mixer-source-picker"
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: 12
        anchors.bottomMargin: 8
        width: implicitWidth
        height: implicitHeight
        active: pane.monitoring && pane.sourceSettingsReady
        maximumPopupWidth: Math.max(100, pane.width - 24)
        maximumPopupHeight: Math.max(90, pane.height - height - 24)
        sourceRows: pane.sourceRows
        onSourceModeRequested: (key, mode) => {
            if (active)
                pane.persistSources(Sources.setMode(
                    Sources.reconcile(pane.sourceState, pane.observedSources), key, mode));
        }
    }
}
