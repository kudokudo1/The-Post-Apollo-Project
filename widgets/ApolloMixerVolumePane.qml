import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris
import "../components"
import "ApolloMixerAppIdentity.js" as AppIdentity
import "ApolloMixerSourcesPolicy.js" as Sources

Item {
    id: pane
    property bool monitoring: visible
    // Off until an explicitly reviewed owner and playback route is deployed.
    property bool dedicatedHifiPreviewEnabled:
        Quickshell.env("POST_APOLLO_HIFI_OWNED_GAIN_UI") === "1"
    // Injectable only so a disposable fixture can exercise the live UI path.
    property var backend: Pipewire
    property string hardwareSettingsPath: backend === Pipewire
        ? Quickshell.dataDir + "/apollo-mixer-hardware-outputs.json" : ""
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

    function physicalOutput(node) {
        if (!node || node.isStream || node.type !== PwNodeType.AudioSink)
            return false;
        const properties = node.properties || {};
        const name = String(properties["node.name"] || node.name || "");
        return /^(alsa_output|bluez_output)\./.test(name)
            && !/(?:^|[._-])(?:monitor|loopback)(?:$|[._-])/i.test(name)
            && properties["node.virtual"] !== "true" && properties["node.virtual"] !== true
            && properties["device.class"] !== "monitor";
    }
    readonly property var speakerCandidates: {
        const all = connected && backend.nodes ? backend.nodes.values : [];
        const found = [];
        for (const node of all) {
            if (node && !node.isStream && node.type === PwNodeType.AudioSink)
                found.push(node);
        }
        return found;
    }
    readonly property var speakerOptions: speakerCandidates.filter(node => physicalOutput(node))
    property var requestedSpeaker: null
    property string speakerRequestStatus: ""
    function requestSpeaker(node) {
        // Selection must still belong to the open picker and the exact inventory.
        if (!speakerPicker.opened || !connected || !node || !node.ready || !node.audio
                || speakerOptions.indexOf(node) < 0 || node === output
                || node === backend.preferredDefaultAudioSink)
            return false;
        requestedSpeaker = node;
        speakerRequestStatus = "REQUESTED // WAITING FOR DEFAULT";
        speakerWait.restart();
        backend.preferredDefaultAudioSink = node;
        return true;
    }
    onOutputChanged: {
        if (requestedSpeaker && output === requestedSpeaker) {
            speakerWait.stop();
            requestedSpeaker = null;
            speakerRequestStatus = "DEFAULT OUTPUT CONFIRMED";
        }
    }
    onSpeakerOptionsChanged: {
        if (requestedSpeaker && speakerOptions.indexOf(requestedSpeaker) < 0) {
            speakerWait.stop();
            requestedSpeaker = null;
            speakerRequestStatus = "REQUESTED OUTPUT UNAVAILABLE";
        }
    }
    Timer {
        id: speakerWait
        objectName: "mixer-output-confirmation-timeout"
        interval: 3500
        onTriggered: pane.speakerRequestStatus = "REQUEST NOT CONFIRMED"
    }

    readonly property var inputCandidate: {
        const node = connected ? backend.defaultAudioSource : null;
        return node && !node.isStream && node.type === PwNodeType.AudioSource ? node : null;
    }
    readonly property var input: {
        const node = inputCandidate;
        if (!node || !node.ready) return null;
        const props = node.properties || {};
        const name = String(props["node.name"] || node.name || "");
        // Unknown, virtual and monitor nodes do not get microphone controls.
        return props["media.class"] === "Audio/Source"
            && /^(alsa_input|bluez_input)\./.test(name)
            && !/(?:^|[._-])(?:monitor|loopback)(?:$|[._-])/i.test(name)
            && props["device.class"] !== "monitor" ? node : null;
    }

    // Immutable serial only: never use a reusable node ID or "auto".
    readonly property string desiredMeterSerial: {
        if (backend !== Pipewire || !input || !input.audio || input.audio.muted !== false)
            return "";
        const serial = input.properties["object.serial"];
        const value = typeof serial === "string" ? serial
            : Number.isSafeInteger(serial) ? String(serial) : "";
        return /^[1-9][0-9]{0,19}$/.test(value) ? value : "";
    }
    property string meterSerial: ""
    property var meterNode: null
    property bool meterPending: false
    property bool meterStopping: false
    property real meterPeak: -1
    readonly property bool meterMatches: !meterStopping && !!meterSerial && meterNode === input
                                          && meterSerial === desiredMeterSerial
    onDesiredMeterSerialChanged: refreshMeter()
    onInputChanged: refreshMeter()
    Component.onCompleted: syncMeter()

    function refreshMeter() {
        if (meterSerial)
            syncMeter();
        else
            Qt.callLater(syncMeter);
    }

    function syncMeter() {
        if (meterSerial) {
            if (!meterMatches) {
                meterPeak = -1;
                meterPending = !!desiredMeterSerial;
                // Stop the old process and wait for exit before starting another.
                if (!meterStopping) {
                    meterStopping = true;
                    micMeter.running = false;
                }
            }
            return;
        }
        if (!desiredMeterSerial)
            return;
        meterPending = false;
        meterPeak = -1;
        meterNode = input;
        meterSerial = desiredMeterSerial;
        micMeter.command = ["/usr/bin/python3", "-B", "-I",
            Quickshell.shellPath("scripts/audio/apollo_mixer_mic_peak.py"), meterSerial];
        micMeter.running = true;
    }

    Process {
        id: micMeter
        stdout: SplitParser {
            onRead: line => {
                if (pane.meterMatches && /^(?:1000|[0-9]{1,3})$/.test(line))
                    pane.meterPeak = Number(line) / 1000;
            }
        }
        onExited: {
            pane.meterSerial = "";
            pane.meterStopping = false;
            pane.meterNode = null;
            pane.meterPeak = -1;
            if (pane.meterPending) {
                pane.meterPending = false;
                Qt.callLater(pane.syncMeter);
            }
        }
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
    // Inventory is observational and only assembled while the picker is open.
    // It does not become a PipeWire tracker, a fader, or a preference record.
    property var mediaPlayers: sources.opened ? Mpris.players.values : []
    readonly property var sourceInventory: Sources.inventory(
        sources.opened && connected && backend.nodes ? backend.nodes.values : [],
        sources.opened && monitoring ? mediaPlayers : [],
        PwNodeType.AudioSink, PwNodeType.AudioSource, output, inputCandidate)
    readonly property var stripRows: {
        const channels = [{node: output, retained: null}, {node: input, retained: null}];
        if (dedicatedHifiPreviewEnabled)
            channels.push({hifi: true});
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
                 ? [pane.output, pane.inputCandidate].filter(node => !!node).concat(pane.rows,
                    speakerPicker.opened ? pane.speakerCandidates : []) : []
    }

    function displayVolume(audio) {
        return audio && Number.isFinite(audio.volume) && audio.volume >= 0
            ? Math.round(audio.volume * 100) + "%" : "—";
    }
    function setPercent(node, audio, kind, percent) {
        if (!connected || !node || !node.ready || !audio || node.audio !== audio
                || !Number.isFinite(percent) || percent < 0)
            return false;
        if (kind === "output" ? node !== output
                : kind === "input" ? node !== input
                : kind !== "stream" || rows.indexOf(node) < 0
                    || Sources.modeFor(sourceState, appIdentity(node).key) === "hide")
            return false;
        const previous = audio.volume;
        const next = percent / 100;
        if (!Number.isFinite(previous) || previous < 0 || next > Math.max(1, previous)
                || next === previous)
            return false;
        audio.volume = next;
        return true;
    }

    function toggleMute(node, audio, kind) {
        if (!connected || !node || !node.ready || !audio || node.audio !== audio
                || typeof audio.muted !== "boolean")
            return false;
        if (kind === "output" ? node !== output
                : kind === "input" ? node !== input
                : kind !== "stream" || rows.indexOf(node) < 0
                    || Sources.modeFor(sourceState, appIdentity(node).key) === "hide")
            return false;
        audio.muted = !audio.muted;
        return true;
    }

    // Same molded family as the deck, with a quiet recess behind each
    // lane. The panel size, strip pitch and hit geometry are independent.
    readonly property var stripPlastic: Colors.shelfPlastic
    readonly property int stripWidth: 112
    readonly property int stripGap: 8
    // Keep the mute perimeter fade inside the still-clipped scroll viewport.
    readonly property int muteGlowClearance: 16
    component VolumeStrip: Item {
        id: strip
        required property var node
        required property string kind
        readonly property bool master: kind === "output"
        readonly property bool microphone: kind === "input"
        readonly property bool endpoint: master || microphone
        required property var retained
        required property bool inViewport
        readonly property bool playbackMeter: kind === "stream" && !!node
        readonly property bool hasMeter: microphone || playbackMeter
        readonly property string streamSerial: {
            if (!playbackMeter || !pane.visible || !inViewport || pane.backend !== Pipewire
                    || !audio || audio.muted !== false || !node.isStream
                    || node.type !== PwNodeType.AudioOutStream)
                return "";
            const props = node.properties || {};
            if (props["media.class"] !== "Stream/Output/Audio")
                return "";
            const serial = props["object.serial"];
            const value = typeof serial === "string" ? serial
                : Number.isSafeInteger(serial) ? String(serial) : "";
            return /^[1-9][0-9]{0,19}$/.test(value) ? value : "";
        }
        property string activeStreamSerial: ""
        property var activeStreamNode: null
        property bool streamStopping: false
        property real streamPeak: -1
        readonly property bool streamMatches: !streamStopping && !!activeStreamSerial
            && activeStreamSerial === streamSerial && activeStreamNode === node
        onStreamSerialChanged: refreshStreamMeter()
        onNodeChanged: refreshStreamMeter()
        Component.onCompleted: refreshStreamMeter()

        function refreshStreamMeter() {
            if (activeStreamSerial)
                syncStreamMeter();
            else
                Qt.callLater(syncStreamMeter);
        }

        function syncStreamMeter() {
            if (activeStreamSerial) {
                if (!streamMatches && !streamStopping) {
                    streamStopping = true;
                    streamPeak = -1;
                    streamExpiry.stop();
                    streamMonitor.running = false;
                }
                return;
            }
            if (!streamSerial)
                return;
            streamStopping = false;
            streamPeak = -1;
            activeStreamNode = node;
            activeStreamSerial = streamSerial;
            streamMonitor.command = ["/usr/bin/python3", "-B", "-I",
                Quickshell.shellPath("scripts/audio/apollo_mixer_mic_peak.py"),
                "--playback", activeStreamSerial];
            streamMonitor.running = true;
        }
        Timer {
            id: streamExpiry
            interval: 500
            onTriggered: strip.streamPeak = -1
        }
        Process {
            id: streamMonitor
            stdout: SplitParser {
                onRead: line => {
                    if (strip.streamMatches && /^(?:1000|[0-9]{1,3})$/.test(line)) {
                        strip.streamPeak = Number(line) / 1000;
                        streamExpiry.restart();
                    }
                }
            }
            onExited: {
                const replaced = strip.streamStopping && !!strip.streamSerial;
                strip.activeStreamSerial = "";
                strip.activeStreamNode = null;
                strip.streamStopping = false;
                strip.streamPeak = -1;
                streamExpiry.stop();
                if (replaced)
                    Qt.callLater(strip.syncStreamMeter);
            }
        }
        width: pane.stripWidth
        readonly property var audio: pane.connected && node && node.ready ? node.audio : null
        readonly property var identity: endpoint ? null : (retained || pane.appIdentity(node))
        readonly property string label: master ? "PC OUTPUT" : microphone ? "PC INPUT"
            : (node ? AppIdentity.dedicatedPlaybackLabel(node.properties, node.name) : "")
                || identity.label
        readonly property string iconSource: !endpoint && identity.icon
            ? Quickshell.iconPath(identity.icon, true) : ""
        readonly property string detail:
            endpoint ? (node ? String(node.nickname || node.description || node.name || "")
                             : microphone ? "NO VERIFIED MIC" : "NO DEFAULT")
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
                text: strip.master ? "🖥" : strip.microphone ? "🎙" : "♫"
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
            objectName: strip.master ? "master-volume-fader"
                        : strip.microphone ? "input-volume-fader" : "stream-volume-fader"
            anchors.top: detailText.bottom
            anchors.topMargin: 5
            anchors.bottom: level.top
            anchors.bottomMargin: 5
            anchors.horizontalCenter: parent.horizontalCenter
            width: 39
            anchors.horizontalCenterOffset: strip.hasMeter ? 17 : 0
            selectorProfile: "step"
            compactVerticalStep: true
            responsiveHardware: true
            insetPlastic: pane.stripPlastic
            enabledSlider: !!strip.audio && Number.isFinite(strip.audio.volume) && strip.audio.volume >= 0
            minimumValue: 0
            maximumValue: Math.max(100, Math.ceil(currentValue))
            currentValue: enabledSlider ? strip.audio.volume * 100 : 0
            valueStep: 1
            Accessible.name: strip.label + " " + strip.detail + (strip.microphone ? " gain" : " volume")
            onStepGestureActiveChanged: {
                strip.gestureNode = stepGestureActive ? strip.node : null;
                strip.gestureAudio = stepGestureActive ? strip.audio : null;
            }
            onValueRequested: percent => {
                if (stepGestureActive && (strip.gestureNode !== strip.node
                        || strip.gestureAudio !== strip.audio))
                    return;
                pane.setPercent(strip.node, strip.audio, strip.kind, percent);
            }
        }
        GohuText {
            id: level
            anchors.bottom: mute.top
            anchors.bottomMargin: 4
            anchors.horizontalCenter: parent.horizontalCenter
            text: pane.displayVolume(strip.audio)
            horizontalAlignment: Text.AlignHCenter
            anchors.horizontalCenterOffset: strip.hasMeter ? 17 : 0
            color: Colors.cyan
        }
        GohuText {
            visible: strip.hasMeter
            anchors.baseline: level.baseline
            anchors.horizontalCenter: meterTrack.horizontalCenter
            font.pixelSize: 9
            text: !strip.audio ? "—"
                  : strip.audio.muted ? "MUTED"
                  : meterTrack.currentPeak >= 0 ? "LIVE"
                  : strip.microphone && pane.meterMatches ? "STARTING" : "—"
            color: Colors.cyan
        }
        Rectangle {
            id: meterTrack
            objectName: strip.microphone ? "microphone-peak-meter" : "playback-peak-meter"
            visible: strip.hasMeter
            readonly property real currentPeak: strip.microphone
                ? (pane.meterMatches ? pane.meterPeak : -1)
                : (strip.streamMatches ? strip.streamPeak : -1)
            anchors.top: detailText.bottom
            anchors.topMargin: 5
            anchors.bottom: level.top
            anchors.bottomMargin: 5
            anchors.horizontalCenter: parent.horizontalCenter
            width: 23
            anchors.horizontalCenterOffset: -24
            color: Colors.black
            border.color: Qt.darker(pane.stripPlastic.edge, 1.3)
            clip: true
            Rectangle {
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.leftMargin: 1
                anchors.bottomMargin: 1
                width: 1
                height: Math.max(0, parent.height - 2)
                color: Qt.alpha(pane.stripPlastic.highlight, 0.34)
            }
            Accessible.role: Accessible.Indicator
            Accessible.name: strip.microphone ? "Default microphone peak level"
                : strip.label + " " + strip.detail + " peak level"
            Rectangle {
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 2
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width - 4
                height: Math.max(0, meterTrack.currentPeak) * Math.max(0, parent.height - 4)
                color: Colors.cyan
            }
        }
        ApolloMixerMuteButton {
            id: mute
            objectName: strip.kind + "-mute"
            anchors.bottom: parent.bottom
            anchors.bottomMargin: pane.muteGlowClearance
            anchors.horizontalCenter: parent.horizontalCenter
            width: 80
            height: 25
            label: strip.audio && strip.audio.muted ? "UNMUTE" : "MUTE"
            selected: !!strip.audio && strip.audio.muted
            available: !!strip.audio && typeof strip.audio.muted === "boolean"
            Accessible.name: label + " " + strip.label + " " + strip.detail
            onLeftClicked: pane.toggleMute(strip.node, strip.audio, strip.kind)
        }
    }

    GohuText {
        id: status
        anchors.top: parent.top
        anchors.left: speakerPicker.right
        anchors.right: hardwareOutputs.left
        anchors.topMargin: 12
        anchors.leftMargin: 8
        anchors.rightMargin: 8
        elide: Text.ElideRight
        text: !pane.connected ? "AUDIO DISCONNECTED"
              : pane.rows.length ? "APP PLAYBACK // LIVE STREAMS"
              : "NO ACTIVE APP PLAYBACK"
        color: Colors.cyan
    }
    function gearLandingRect(target) {
        const bus = hardwareOutputs.mapToItem(target, 0, hardwareOutputs.height);
        const bottom = mapToItem(target, width, height);
        const right = bottom.x - 8;
        const left = Math.max(mapToItem(target, width * .46, 0).x, Math.min(bus.x, right - 108));
        return Qt.rect(left, bus.y + 8, Math.max(0, right - left),
            Math.max(0, bottom.y - bus.y - 16));
    }

    ApolloMixerHardwareOutputs {
        id: hardwareOutputs
        objectName: "mixer-hardware-output-slots"
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: 6
        anchors.rightMargin: 12
        availableWidth: Math.max(0, Math.min(pane.width * 0.67, pane.width - 58))
        popupHeight: Math.max(90, Math.min(260, pane.height - height - 24))
        active: pane.monitoring
        options: pane.speakerOptions
        settingsPath: pane.hardwareSettingsPath
    }
    ApolloMixerOutputPicker {
        id: speakerPicker
        objectName: "mixer-output-picker"
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.topMargin: 6
        anchors.leftMargin: 12
        width: 28
        height: width
        active: pane.monitoring
        options: pane.speakerOptions
        currentOutput: pane.output
        preferredOutput: pane.connected ? pane.backend.preferredDefaultAudioSink : null
        requestStatus: pane.speakerRequestStatus
        maximumPopupWidth: Math.max(100, pane.width - 24)
        maximumPopupHeight: Math.max(90, pane.height - height - 24)
        onOutputRequested: node => pane.requestSpeaker(node)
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
        delegate: Loader {
            id: stripLoader
            required property var modelData
            required property int index
            width: pane.stripWidth
            height: ListView.view.height
            readonly property bool inViewport: ListView.view
                && x + width > ListView.view.contentX
                && x < ListView.view.contentX + ListView.view.width
            sourceComponent: modelData.hifi ? ownedHifi : playback
            // Paint underneath the Loader's item, including the optional Hi-Fi
            // strip. No pointer handler and no new claimed audio function.
            Loader {
                objectName: "apolloMixerStripPocket"
                anchors.fill: parent
                anchors.margins: 2
                z: -1
                active: stripLoader.inViewport
                sourceComponent: Item {
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: Qt.darker(pane.stripPlastic.base, 1.58) }
                            GradientStop { position: .68; color: Qt.darker(pane.stripPlastic.base, 1.30) }
                            GradientStop { position: 1; color: Qt.darker(pane.stripPlastic.base, 1.45) }
                        }
                    }
                    PlasticEngravedInset {
                        anchors.fill: parent
                        material: pane.stripPlastic
                        ink: Qt.alpha(pane.stripPlastic.edge, .68)
                        shallow: true
                        notchedOuterFacet: true
                        innerCornerFacets: true
                    }
                }
            }
            Component {
                id: ownedHifi
                ApolloMixerHifiFader {
                    monitoring: pane.monitoring
                    insetPlastic: pane.stripPlastic
                }
            }
            Component {
                id: playback
                VolumeStrip {
                    kind: stripLoader.index === 0 ? "output" : stripLoader.index === 1 ? "input" : "stream"
                    node: stripLoader.modelData.node
                    retained: stripLoader.modelData.retained
                    inViewport: stripLoader.inViewport
                }
            }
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
        inventoryRows: pane.sourceInventory
        onSourceModeRequested: (key, mode) => {
            if (active)
                pane.persistSources(Sources.setMode(
                    Sources.reconcile(pane.sourceState, pane.observedSources), key, mode));
        }
    }
}
