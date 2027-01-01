import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import "../components"
import "../services/media/MprisExactStreamSelection.js" as Exact
import "MediaDeckPx6EqPreview.js" as EqPreview

Item {
    id: bank
    required property bool monitoring
    property bool keepHardwareVisible: false
    property bool patchActive: false
    readonly property string patchTicket: speakerMix.patchTicket
    readonly property string masterTicket: speakerMix.masterTicket
    readonly property bool masterAvailable: speakerMix.masterAvailable
    readonly property real masterVolume: speakerMix.masterVolume
    function requestMasterVolume(value,ticket=masterTicket) {
        return speakerMix.requestMasterVolume(value,ticket);
    }
    readonly property var patchAudio: speakerMix.nodeFor("patch")?.audio ?? null
    property int meterRangeFloor: -42
    property int meterBrightness: 100
    property bool showEqPresets: false
    property bool eqBypassed: false
    property var eqPresets: ({})
    property var eqIntentPresets: eqPresets
    property var eqLiveChannels: []
    signal eqEdited(string key, int db)
    property bool trackShift: false
    property bool trackNavigationEnabled: false
    signal trackInspectRequested(string channel)
    signal trackBandInspected(string channel, string band)
    property bool fxSendContext: false
    property bool fxTwoSelectContext: false
    property bool fxTwoLive: false
    signal fxTwoTargetRequested(string channel)
    property bool fxSendLive: false
    property string fxArmedChannel: ""
    signal fxSendToggled(string channel)
    signal fxSendHeld(string channel, bool down)
    signal fxSendPointer(string channel, var grip, point position)
    readonly property bool showHardware: monitoring || keepHardwareVisible
    property string libraryPeer: ""
    property string radioPeer: ""
    property var weatherPort: null
    readonly property string weatherPeer: weatherPort?.playbackPeer ?? ""
    property var empressOwner: null
    property bool hasRecorderChannel: false
    property var recorderPort: null
    // Post-gain sample from the exact playing take. Never a sink or mic monitor.
    property real recorderPlaybackPeak: 0
    property var insetPlastic: null
    property Item readoutHost: null
    property real screenWidth: Math.min(76, Math.max(52, Math.round(width * 0.43)))
    property real screenHeight: Math.min(height, Math.max(72, screenWidth + 16))
    property real screenTop: 0
    property real besideFaderTop: 28
    property real fxTrackTop: -1
    property real fxTrackBottom: -1
    property real fxMeterTop: -1
    property real bottomKeyCenter: -1
    property real firstJackCenter: -1
    property real outputJackCenter: -1
    property real jackPitch: 0
    readonly property bool jackAligned: firstJackCenter >= 0 && outputJackCenter > firstJackCenter && jackPitch > 0
    readonly property var systemNode: monitoring && backend?.ready === true ? backend.defaultAudioSink ?? null : null
    readonly property bool systemReady: systemNode?.ready === true && !!systemNode.audio
        && Number.isFinite(systemNode.audio.volume) && systemNode.audio.volume >= 0
    readonly property var jackSlots: ({recorder: 0, library: hasRecorderChannel ? 1 : 0, radio: hasRecorderChannel ? 2 : 1,
        weather: hasRecorderChannel ? 3 : 2, empress: hasRecorderChannel ? 4 : 3})
    function jackCenter(channel) {
        return channel === "system" ? outputJackCenter : firstJackCenter + jackSlots[channel] * jackPitch;
    }
    readonly property Item readout: readoutHost || standaloneReadout
    readonly property bool besideScreen: width - screenWidth - 8 >= Math.max(57, 27 * channels.length + 8)
    MediaDeckPx6PrivateSpeakerMix { id: speakerMix; monitoring: bank.monitoring }
    function audioOutputEpoch(id) { return speakerMix.audioOutputEpoch(id); }
    readonly property var exactRecorderInput: speakerMix.exactRecorderInput
    readonly property bool mixing: backend === Pipewire && speakerMix.requested
    property var backend: Pipewire
    // Production uses the existing ownership-checked MPD gain command; a
    // disposable fixture can provide fake readback without touching audio.
    property Component ownedGainFactory: Component {
        ApolloMixerHifiFader { monitoring: false; visible: false; steadyGainControl: true }
    }

    readonly property var audioNodes: monitoring && backend?.ready === true
        ? backend.nodes.values.filter(node => node && node.isStream && node.type === PwNodeType.AudioOutStream) : []
    readonly property var libraryNodes: libraryPeer ? namedNodes("mpd.post-apollo-hifi-owned") : []
    readonly property var radioNodes: radioPeer ? namedNodes("mpd.post-apollo-hifi-radio-owned") : []
    readonly property var weatherNodes: weatherPeer ? namedNodes("mpd.post-apollo-weather-radio-owned") : []
    readonly property var empressCandidate: empressOwner?.chosen ?? null
    readonly property var empressNode: empressCandidate && audioNodes.includes(empressCandidate)
        ? empressCandidate : null

    // Status only: observing the current input never creates an audio capture or route.
    readonly property var microphoneNode: {
        const node = monitoring && backend?.ready === true ? backend.defaultAudioSource ?? null : null;
        const props = node?.properties ?? {};
        const name = String(props["node.name"] || node?.name || "");
        return node && !node.isStream && props["media.class"] === "Audio/Source"
            && /^(alsa_input|bluez_input)\./.test(name)
            && !/(?:^|[._-])(?:monitor|loopback)(?:$|[._-])/i.test(name)
            && props["device.class"] !== "monitor" ? node : null;
    }
    readonly property string microphoneStatus: microphoneNode?.ready !== true
        || typeof microphoneNode.audio?.muted !== "boolean" ? "unavailable"
        : microphoneNode.audio.muted ? "muted" : "ready"
    readonly property var trackedNodes: backend === Pipewire
        ? [...new Set([...libraryNodes, ...radioNodes, ...weatherNodes,
            ...(systemNode ? [systemNode] : []), ...(microphoneNode ? [microphoneNode] : [])])] : []
    PwObjectTracker { objects: bank.trackedNodes }

    function namedNodes(name) {
        return audioNodes.filter(node => (node.properties?.["node.name"] || node.name) === name);
    }

    // A native MPD node can expose the process identity only through its
    // PipeWire Client. Resolve that relationship in a read-only helper.
    readonly property string proofRequest: backend === Pipewire && monitoring
        && (libraryNodes.length || radioNodes.length || weatherNodes.length)
        ? JSON.stringify([libraryPeer, radioPeer, weatherPeer,
            libraryNodes.map(node => [node.id, node.properties?.["object.serial"]]),
            radioNodes.map(node => [node.id, node.properties?.["object.serial"]]),
            weatherNodes.map(node => [node.id, node.properties?.["object.serial"]])]) : ""
    property string activeProofRequest: ""
    property var proof: ({})
    onProofRequestChanged: {
        proof = {};
        if (ownershipProbe.running)
            ownershipProbe.running = false;
        else
            Qt.callLater(refreshProof);
    }
    Component.onCompleted: Qt.callLater(refreshProof)
    function refreshProof() {
        if (!proofRequest || ownershipProbe.running)
            return;
        activeProofRequest = proofRequest;
        ownershipProbe.exec(["/usr/bin/python3", "-B",
            Quickshell.shellPath("scripts/media/px6_native_meter_bindings.py"), libraryPeer, radioPeer, weatherPeer]);
    }
    Process {
        id: ownershipProbe
        stdout: StdioCollector { id: ownershipReply }
        onExited: (exitCode, exitStatus) => {
            if (bank.activeProofRequest !== bank.proofRequest) {
                Qt.callLater(bank.refreshProof);
                return;
            }
            if (exitCode !== 0 || exitStatus !== 0 || ownershipReply.text.length > 256)
                return;
            try {
                const reply = JSON.parse(ownershipReply.text);
                bank.proof = {library: Exact.serial(reply.library), radio: Exact.serial(reply.radio),
                    weather: Exact.serial(reply.weather)};
            } catch (_) {}
        }
    }
    function ownedNode(candidates, peer, role) {
        // The existing player owner supplies pid:start-ticks, not a title.
        const pid = /^([1-9][0-9]*):[0-9]+$/.exec(peer)?.[1];
        if (!pid || candidates.length !== 1)
            return null;
        const node = candidates[0];
        if (node.properties?.["media.class"] !== "Stream/Output/Audio")
            return null;
        if (backend !== Pipewire)
            return String(node.properties?.["application.process.id"] ?? "") === pid ? node : null;
        const serial = Exact.serial(node.properties?.["object.serial"]);
        return serial && proof[role] === serial ? node : null;
    }

    // Strip identities follow the hardware positions, not the currently available sources.
    readonly property var channels: showHardware
        ? (hasRecorderChannel ? ["recorder", "library", "radio", "weather", "empress", "system"]
            : ["library", "radio", "weather", "empress", "system"]) : []
    readonly property real screenRowHeight: readout.height / (channels.length + (patchTicket ? 2 : 1))

    // Temporary home-screen readout only. Menus retain priority and no
    // EQ projection survives a hidden/unavailable home or an explicit EQ gate.
    property string inspectedEqKey: ""
    readonly property var eqSelection: EqPreview.describe(channels,eqPresets,inspectedEqKey)
    readonly property bool eqReadoutActive: !!eqSelection && showEqPresets && !eqBypassed
        && monitoring && eqDeck.visible && !!readout?.visible
    function clearEqInspection() {
        eqReadoutTimer?.stop();
        inspectedEqKey = "";
    }
    function inspectEq(key, held) {
        if (!showEqPresets || eqBypassed || !monitoring || !readout.visible
                || !eqDeck.enabled || !EqPreview.describe(channels,eqPresets,key)) return;
        inspectedEqKey = key;
        if (held) eqReadoutTimer.stop();
        else eqReadoutTimer.restart();
    }
    onMonitoringChanged: if (!monitoring) clearEqInspection()
    onEqBypassedChanged: if (eqBypassed) clearEqInspection()
    onShowEqPresetsChanged: if (!showEqPresets) clearEqInspection()
    Connections {
        target: bank.readout
        function onVisibleChanged() { if (!bank.readout.visible) bank.clearEqInspection(); }
    }
    Timer {
        id: eqReadoutTimer
        interval: 2300
        onTriggered: bank.clearEqInspection()
    }

    Item {
        id: standaloneReadout
        width: bank.screenWidth
        height: bank.screenHeight
        clip: true
    }

    Item {
        parent: bank.readout
        objectName: "mediaDeckPx6MicrophoneStatus"
        y: Math.round(bank.channels.length * bank.screenRowHeight)
        width: parent.width
        height: bank.screenRowHeight
        visible: bank.showHardware && !bank.eqReadoutActive && height >= 8
        clip: true
        Accessible.role: Accessible.Indicator
        Accessible.name: "Microphone input: " + bank.microphoneStatus
        Accessible.description: "Status only. No microphone capture or monitoring."
        GohuText {
            anchors.verticalCenter: parent.verticalCenter
            text: "MIC"
            color: Colors.cyan
            font.pixelSize: parent.width < 34 ? 6 : 8
        }
        GohuText {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            text: parent.width < 34 ? (bank.microphoneStatus === "ready" ? "+" : bank.microphoneStatus === "muted" ? "×" : "—")
                : bank.microphoneStatus === "ready" ? "RDY" : bank.microphoneStatus === "muted" ? "MUTE" : "—"
            color: Colors.cyan
            opacity: bank.microphoneStatus === "ready" ? 1 : 0.58
            font.pixelSize: parent.width < 34 ? 6 : 8
        }
    }

    Item {
        parent: bank.readout
        objectName: "mediaDeckPx6PatchReadout"
        y: Math.round((bank.channels.length + 1) * bank.screenRowHeight)
        width: parent.width
        height: parent.height - y
        visible: bank.showHardware && !bank.eqReadoutActive && bank.patchTicket !== "" && height >= 8
        Accessible.role: Accessible.Button
        Accessible.name: "Patch In: " + (bank.patchActive ? "adjust level or mute" : "unpatched")
        Accessible.onPressAction: {
            if (bank.patchActive && bank.patchAudio) bank.patchAudio.muted = !bank.patchAudio.muted;
        }
        GohuText {
            anchors.verticalCenter: parent.verticalCenter
            text: parent.width < 46 ? "IN" : "PATCH"
            color: Colors.cyan
            font.pixelSize: 7
        }
        GohuText {
            anchors { right: patchMute.left; rightMargin: 1; verticalCenter: parent.verticalCenter }
            text: !bank.patchActive || !bank.patchAudio ? "—"
                : String(Math.round((bank.patchAudio.volume || 0) * 100)) + "%"
            color: Colors.cyan
            font.pixelSize: 7
        }
        MouseArea {
            anchors { left:parent.left; right:patchMute.left; top:parent.top; bottom:parent.bottom }
            enabled: bank.patchActive && !!bank.patchAudio && bank.monitoring
            onClicked: mouse => bank.patchAudio.volume = Math.max(0, Math.min(1, mouse.x / width))
            onWheel: wheel => {
                bank.patchAudio.volume = Math.max(0, Math.min(1,
                    bank.patchAudio.volume + Math.sign(wheel.angleDelta.y) * 0.05));
                wheel.accepted = true;
            }
        }
        MouseArea {
            id: patchMute
            objectName: "mediaDeckPx6PatchMute"
            width: 10
            anchors { right:parent.right; top:parent.top; bottom:parent.bottom }
            enabled: bank.patchActive && !!bank.patchAudio && bank.monitoring
            onClicked: bank.patchAudio.muted = !bank.patchAudio.muted
            GohuText {
                anchors.centerIn: parent
                text: "M"
                color: bank.patchAudio?.muted ? Colors.magenta : Colors.cyan
                opacity: patchMute.enabled ? 1 : .45
                font.pixelSize: 7
            }
        }
    }

    MediaDeckPx6EqReadout {
        parent: bank.readout
        anchors.fill: parent
        visible: bank.eqReadoutActive
        selection: bank.eqSelection
        live: bank.eqLiveChannels.includes(bank.eqSelection?.channel)
    }

    property var mountedStrips: ({})
    function setMountedStrip(role, item) {
        const next = Object.assign({}, mountedStrips);
        next[role] = item;
        mountedStrips = next;
    }
    function socketLevel(role) {
        return monitoring ? mountedStrips[role]?.socketLevel ?? "idle" : "idle";
    }
    // The external SYS control link may share only this exact default-sink
    // witness; once PX-6 controls its private mix, SYS is a different input.
    readonly property var systemMonitorSocketNode: !mixing && systemReady
        && systemNode.type === PwNodeType.AudioSink && !systemNode.isStream
        && systemNode.properties?.["media.class"] === "Audio/Sink"
        && typeof systemNode.audio?.muted === "boolean"
        && !!Exact.serial(systemNode.properties?.["object.serial"]) ? systemNode : null
    readonly property string speakerSocketLevel: mixing && monitoring && channels.some(role => socketLevel(role) === "live")
        ? "live" : "idle"

    Item {
        id: faderDeck
        objectName: "mediaDeckPx6ChassisFaders"
        readonly property real topClearance: bank.jackAligned || bank.besideScreen
            ? bank.besideFaderTop : bank.screenTop + bank.screenHeight + 8
        width: !bank.jackAligned && bank.besideScreen ? bank.width - bank.screenWidth - 8 : bank.width
        x: !bank.jackAligned && bank.besideScreen ? bank.screenWidth + 8 : 0
        // Keep the original 23px meter's lower edge, with 3px clearance above the rail.
        readonly property int meterAllowance: 26
        readonly property bool sharedBottomRow: bank.bottomKeyCenter >= 0
        readonly property int preferredMuteHeight: sharedBottomRow ? 34 : 37
        readonly property real preferredBottom: sharedBottomRow
            ? Math.min(bank.height, bank.bottomKeyCenter + preferredMuteHeight / 2) : bank.height
        // Mute height + 11px legend + the two gaps below the rail.
        readonly property int muteAllowance: preferredMuteHeight + 17
        readonly property bool alignFxTracks: bank.jackAligned
            && bank.fxTrackTop - meterAllowance >= 0
            && bank.fxTrackBottom - bank.fxTrackTop >= 36
            && bank.fxTrackBottom + muteAllowance <= bank.height
        height: alignFxTracks
            ? Math.max(bank.fxTrackBottom + muteAllowance, sharedBottomRow ? preferredBottom : 0)
                - (bank.fxTrackTop - meterAllowance)
            : bank.jackAligned ? Math.max(0, Math.min(154, preferredBottom - topClearance))
            : Math.max(0, bank.height - topClearance)
        y: alignFxTracks ? bank.fxTrackTop - meterAllowance
            : bank.jackAligned ? preferredBottom - height : topClearance
        Repeater {
            model: bank.channels
            onItemAdded: (index, item) => bank.setMountedStrip(item.modelData, item)
            onItemRemoved: (index, item) => bank.setMountedStrip(item.modelData, null)
            delegate: ChannelStrip {
                x: bank.jackAligned ? bank.jackCenter(modelData) - width / 2
                    : Math.round(index * faderDeck.width / bank.channels.length)
                width: bank.jackAligned ? Math.min(42, Math.max(0, bank.jackPitch - 1))
                    : Math.floor(faderDeck.width / bank.channels.length)
                height: faderDeck.height
            }
        }
    }

    // The TX-6-style rows follow the six jack centers; never move the
    // meters, rails, or bottom keys to make this optional layer fit.
    Item {
        id: eqDeck
        objectName: "mediaDeckPx6EqPresetBank"
        anchors.left: parent.left
        anchors.right: parent.right
        y: Math.max(19, bank.besideFaderTop)
        readonly property real meterTop: faderDeck.y + (faderDeck.alignFxTracks && bank.fxMeterTop >= 0
            ? Math.min(0, bank.fxMeterTop - faderDeck.y) : 0) - (faderDeck.sharedBottomRow ? 5 : 0)
        readonly property real radiusLimit: Math.min(21, bank.jackPitch - 4)
        height: Math.max(0, meterTop - y - 4)
        readonly property int labelGap: 10
        readonly property real slotHeight: Math.min(25, (height - labelGap) / 3)
        // Width still determines the painted cap. Only consume spare vertical
        // space between the fixed first row and the protected meter boundary.
        readonly property real preferredRowPitch: Math.round(bank.height / 8)
        readonly property real maxRowPitch: (height - labelGap - slotHeight) / 2
        readonly property real rowPitch: Math.max(slotHeight, Math.min(preferredRowPitch, maxRowPitch))
        visible: bank.showHardware && bank.showEqPresets && bank.jackAligned && slotHeight >= 12 && radiusLimit >= 10
        enabled: bank.monitoring && visible
        onVisibleChanged: if (!visible) bank.clearEqInspection()
        GohuText {
            x: Math.max(0, bank.firstJackCenter - eqDeck.radiusLimit / 2)
            y: 0
            color: bank.eqBypassed ? "#776b80" : "#a79ab1"
            font.pixelSize: 7
            text: bank.eqBypassed ? "EQ PRESET / OFF" : !bank.eqLiveChannels.length ? "EQ PRESET / DRY" : bank.channels.every(c=>bank.eqLiveChannels.includes(c)) ? "EQ / LIVE" : "EQ / MIXED"
        }
        Repeater {
            model: bank.channels
            Item {
                required property string modelData
                readonly property string channel: modelData
                x: bank.jackCenter(channel) - width / 2
                width: eqDeck.radiusLimit
                height: eqDeck.height
                Repeater {
                    model: [{id: "high", mark: "#64b9ef"}, {id: "mid", mark: "#ef943d"}, {id: "low", mark: "#e8e3e7"}]
                    MediaDeckPx6BandDial {
                        required property int index
                        required property var modelData
                        readonly property string key: parent.channel + "/" + modelData.id
                        objectName: "mediaDeckPx6Eq_" + parent.channel + "_" + modelData.id
                        width: parent.width
                        height: eqDeck.slotHeight
                        y: eqDeck.labelGap + index * eqDeck.rowPitch
                        inputAvailable: eqDeck.enabled && !bank.eqBypassed
                        gain: EqPreview.setting(bank.eqPresets,parent.channel,modelData.id)
                        requestedGain: EqPreview.setting(bank.eqIntentPresets,parent.channel,modelData.id)
                        live: bank.eqLiveChannels.includes(parent.channel)
                        accent: modelData.mark
                        label: parent.channel + " " + modelData.id + (live?" EQ":" EQ preset")
                        onInspected: held => {
                            bank.inspectEq(key, held);
                            if (held) bank.trackBandInspected(parent.channel, modelData.id);
                        }
                        onEdited: value => bank.eqEdited(key, value)
                    }
                }
            }
        }
    }

    component ChannelStrip: Item {
        id: strip
        required property string modelData
        required property int index
        readonly property bool system: modelData === "system"
        readonly property bool recorder: modelData === "recorder"
        readonly property bool empress: modelData === "empress"
        readonly property bool radio: modelData === "radio"
        readonly property bool weather: modelData === "weather"
        readonly property string label: system ? (bank.mixing ? "SYSTEM MIX INPUT" : "SYSTEM OUTPUT") : recorder ? "PX-7 RECORDER" : empress ? "EMPRESS" : weather ? "WEATHER RADIO" : radio ? "RADIO" : "LIBRARY"
        readonly property string shortLabel: system ? "SYS" : recorder ? "REC" : empress ? "EMP" : weather ? "WX" : radio ? "RAD" : "LIB"
        readonly property string peer: system || recorder ? "" : weather ? bank.weatherPeer : radio ? bank.radioPeer : bank.libraryPeer
        readonly property var node: bank.mixing ? speakerMix.nodeFor(modelData) : recorder ? null : system ? bank.systemNode : empress ? bank.empressNode
            : bank.ownedNode(weather ? bank.weatherNodes : radio ? bank.radioNodes : bank.libraryNodes, peer, modelData)
        readonly property var audio: node?.ready ? node.audio : null
        readonly property string serial: Exact.serial(node?.properties?.["object.serial"])
        readonly property var owner: bank.mixing ? node : recorder ? bank.recorderPort : system ? node : empress ? bank.empressOwner : weather ? bank.weatherPort : ownedGain.item
        readonly property var ticket: bank.mixing ? node : recorder ? owner?.mixerTicket : system ? node : empress ? owner?.ticket : weather ? owner?.gainTicket : owner?.epoch
        readonly property real volume: bank.mixing ? (audio?.volume ?? -0.01) * 100 : recorder ? owner?.mixerGainPercent ?? -1 : system ? (bank.systemReady ? (audio?.volume ?? -0.01) * 100 : -1) : empress ? (owner?.audio?.volume ?? -0.01) * 100
            : weather ? owner?.gainPercent ?? -1 : owner?.gain ?? -1
        readonly property bool canSet: bank.monitoring && (bank.mixing ? !!serial && !!audio && volume >= 0 : recorder ? !!ticket : system ? bank.systemReady && !!serial : empress
            ? !!node && !!ticket && !!serial && owner?.canSetVolume === true
            : weather ? !!ticket && volume >= 0 : owner?.available === true)
        readonly property var muteTarget: bank.mixing
            ? (canSet && typeof audio?.muted === "boolean" ? {node, audio, serial, ticket} : null)
            : recorder ? (canSet ? ticket : null)
            : canSet && !!serial && typeof audio?.muted === "boolean"
            && (system ? node === bank.systemNode && node.properties?.["media.class"] === "Audio/Sink"
                : empress ? !!ticket && owner?.audio === audio && bank.audioNodes.includes(node)
                : !!peer)
            ? {node, audio, serial, ticket} : null
        // Peak from the exact source witness; a drawn patch isn't a signal.
        readonly property string socketLevel: !bank.monitoring ? "idle"
            : canToggleMute && muted ? "muted"
            : canSet && (!system || volume > 0) && bar.currentPeak > 0.0001 ? "live" : "idle"
        readonly property bool muted: recorder && !bank.mixing ? owner?.mixerMuted === true : muteTarget?.audio.muted === true
        readonly property bool canToggleMute: canSet && !!muteTarget && (bank.mixing || !empress || owner?.canMute === true)
        function toggleMute(target, previousMuted) {
            if (recorder && !bank.mixing)
                return canToggleMute && target === ticket && owner.requestMixerMute(target, previousMuted);
            if (!canToggleMute || target !== muteTarget || target.node !== node
                    || !node.ready || node.audio !== target.audio || target.audio.muted !== previousMuted
                    || Exact.serial(node.properties?.["object.serial"]) !== target.serial)
                return false;
            // Empress keeps its existing bus-owner revalidation for external apps.
            if (empress && !bank.mixing) return owner.toggleMute();
            target.audio.muted = !previousMuted;
            return true;
        }
        property var heldTicket: null
        property string heldPeer: ""
        property string heldSerial: ""
        objectName: "mediaDeckPx6Channel_" + modelData

        function requestVolume(value) {
            const next = Math.round(value);
            if (!canSet || !Number.isInteger(next)
                    || (fader.stepGestureActive
                        && (heldTicket !== ticket || heldPeer !== peer || heldSerial !== serial)))
                return;
            if (bank.mixing) {
                if (node === speakerMix.nodeFor(modelData) && next >= 0 && next <= 100)
                    audio.volume = next / 100;
                return;
            }
            if (system) {
                // Same default sink as the system volume bar. Never select or unmute it.
                if (node === bank.systemNode && node.ready && node.audio
                        && Exact.serial(node.properties?.["object.serial"]) === serial
                        && next >= 0 && next <= Math.max(100, Math.ceil(volume)))
                    node.audio.volume = next / 100;
                return;
            }
            if (recorder) owner.requestMixerGain(next, ticket);
            else if (weather) owner.requestGain(next, ticket);
            else owner.setGain(next);
        }

        Loader {
            id: ownedGain
            active: bank.monitoring && !bank.mixing && !!strip.peer && !strip.weather
            sourceComponent: bank.ownedGainFactory
        }
        Binding { target: ownedGain.item; property: "dedicatedOwnerPeer"; value: strip.peer; when: !!ownedGain.item }
        Binding { target: ownedGain.item; property: "dedicatedDeckRadioRoute"; value: strip.radio; when: !!ownedGain.item }
        Binding { target: ownedGain.item; property: "dedicatedRouteSelected"; value: true; when: !!ownedGain.item }
        Binding { target: ownedGain.item; property: "dedicatedRouteOnly"; value: true; when: !!ownedGain.item }
        Binding { target: ownedGain.item; property: "requireDedicatedPeer"; value: true; when: !!ownedGain.item }
        Binding { target: ownedGain.item; property: "monitoring"; value: bank.monitoring; when: !!ownedGain.item }
        Timer {
            running: bank.monitoring && !!ownedGain.item
            interval: 1400
            repeat: true
            onTriggered: ownedGain.item?.refresh()
        }

        LivePeak {
            id: peak
            sinkMonitor: strip.system && !bank.mixing
            desiredSerial: bank.backend === Pipewire && bank.monitoring && strip.canSet && strip.audio?.muted === false
                && (bank.mixing || !strip.system || strip.node?.properties?.["media.class"] === "Audio/Sink") ? strip.serial : ""
            desiredNode: strip.node
        }

        CredenzaEngravedText {
            id: faderLabel
            objectName: "mediaDeckPx6ChannelEngraving_" + strip.modelData
            anchors {
                bottom: muteKey.top
                bottomMargin: faderDeck.alignFxTracks && faderDeck.sharedBottomRow ? 5 : 3
                horizontalCenter: parent.horizontalCenter
            }
            width: strip.width
            height: 11
            alignment: Text.AlignHCenter
            text: strip.shortLabel
            ink: Colors.cyan
            recess: bank.insetPlastic?.recess ?? "#0B0610"
            highlight: bank.insetPlastic?.highlight ?? "#907B9D"
            pixelSize: Math.max(5, Math.min(8, Math.floor(strip.width / (strip.shortLabel.length * 0.65))))
            luminousCut: true
            sharpDeepCut: true
            outerStrength: 0.48
        }
        SelectorSlider {
            id: fader
            objectName: "mediaDeckPx6Fader_" + strip.modelData
            anchors.horizontalCenter: parent.horizontalCenter
            y: faderDeck.alignFxTracks ? faderDeck.meterAllowance : bar.restingTop + bar.height + 1
            height: faderDeck.alignFxTracks ? bank.fxTrackBottom - bank.fxTrackTop
                : Math.max(0, faderLabel.y - y - 3)
            compactVerticalRailInset: faderDeck.alignFxTracks ? 0 : 8
            width: Math.min(26, Math.max(0, parent.width - 2))
            visible: height >= 36
            slimVerticalTrack: true
            quietVerticalGripLight: true
            emissiveVerticalRail: true
            insetMetalVerticalTrack: true
            compactVerticalStep: true
            insetPlastic: bank.insetPlastic
            selectorProfile: "step"
            horizontalLayout: false
            responsiveHardware: true
            minimumValue: 0
            maximumValue: !bank.mixing && (strip.empress || strip.system) ? Math.max(100, Math.ceil(strip.volume)) : 100
            currentValue: Math.max(0, strip.volume)
            enabledSlider: strip.canSet
            valueStep: 1
            Accessible.name: strip.label + " volume"
            onStepGestureActiveChanged: {
                strip.heldTicket = stepGestureActive ? strip.ticket : null;
                strip.heldPeer = stepGestureActive ? strip.peer : "";
                strip.heldSerial = stepGestureActive ? strip.serial : "";
            }
            onValueRequested: value => strip.requestVolume(value)
        }
        // A small engraved registration dot, not another live meter or control.
        Rectangle {
            objectName: "mediaDeckPx6ChannelIndexDot_" + strip.modelData
            anchors.horizontalCenter: faderLabel.horizontalCenter
            readonly property real railEnd: fader.y + fader.height
            readonly property real gap: faderLabel.y - railEnd
            y: Math.round(railEnd + (gap - height) / 2)
            width: 3
            height: width
            radius: width / 2
            visible: faderDeck.sharedBottomRow && fader.visible && gap >= 8
            antialiasing: true
            color: bank.insetPlastic?.recess ?? "#0B0610"
            border.width: 1
            border.color: Qt.alpha(bank.insetPlastic?.highlight ?? "#907B9D", 0.58)
        }
        PlaybackTransportKey {
            id: muteKey
            objectName: "mediaDeckPx6Mute_" + strip.modelData
            anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
            // Retain the existing width independently of the shallower cap.
            readonly property int previousHeight: Math.max(19, Math.min(37, Math.floor(strip.height - 72)))
            height: Math.min(faderDeck.preferredMuteHeight, previousHeight)
            width: Math.min(25, previousHeight - 6, Math.max(0, strip.width - 1))
            visible: strip.height >= 65
            readonly property bool fxSending: bank.fxSendContext
            readonly property bool fxSelecting: bank.fxTwoSelectContext
            readonly property bool navigating: !fxSending && !fxSelecting && bank.trackNavigationEnabled && bank.trackShift
            property bool fxPressCaptured: false
            property bool fxClickSuppressed: false
            available: fxSending || fxSelecting || navigating || !!target
            enabled: interactive
            readonly property bool interactive: visible && (fxSending || fxSelecting || navigating || strip.canToggleMute)
            readonly property var target: strip.muteTarget
            signal toggleRequested(var requestedTarget, bool previousMuted)

            symbol: "four-point-star"
            compactMaterial: bank.insetPlastic ?? Colors.forestPlastic("post-apollo-black")
            compactCapColor: Qt.darker(Colors.black, 1.16)
            compactInnerEdgeHighlight: compactMaterial.highlight
            compactStateSpill: true
            compactBrushedMetal: true
            compactSmallGlyph: true
            compactGlyphVerticalOffset: -2
            compactChannelTransportIdle: true
            compactLatched: fxSending && bank.fxArmedChannel === strip.modelData
            compactChannelInk: muteFeedback.stateInk
            compactChannelPreviewInk: muteFeedback.previewInk
            MediaDeckMuteFeedback { id: muteFeedback; muted: strip.muted }
            accessibleLabel: (fxSending ? (compactLatched ? "Release FX I send " : "Arm FX I send ") : fxSelecting ? "Select FX II insert " : navigating ? "Track settings " : strip.muted ? "Unmute " : "Mute ") + strip.label
            Accessible.description: fxSending ? "Click to arm or release; rotate the selector separately. Holding and dragging also adjusts the "+(bank.fxSendLive?"owned":"dry")+" reverb send; does not mute" : fxSelecting ? "Select this insert target or tap it again for MAIN; "+(bank.fxTwoLive?"actual owner":"dry preview") : navigating ? "Inspect this track’s dry parameter settings" : bank.mixing ? "Mutes only this channel in the PX-6 speaker mix"
                : strip.system ? "Mutes the current default output device" : "Mutes only this playback stream"

            pinActivation: true
            reportHeldPointerMotion: fxSending && fxPressCaptured
            onPressStateChanged: down => {
                if (down && fxSending) {
                    fxPressCaptured = true;
                    fxClickSuppressed = keyHeld;
                    bank.fxSendHeld(strip.modelData,true);
                } else if (!down && fxPressCaptured) {
                    fxPressCaptured = false;
                    bank.fxSendHeld(strip.modelData,false);
                    // Qt's click follows release synchronously. A held drag
                    // or keyboard hold must not toggle the pointer latch.
                    Qt.callLater(() => { if (!fxPressCaptured) fxClickSuppressed=false; });
                }
            }
            onHeldPointerMoved: position => {
                if (fxSending && fxPressCaptured) {
                    if (Math.abs(position.x-width/2)>width/2 || Math.abs(position.y-height/2)>height/2)
                        fxClickSuppressed = true;
                    bank.fxSendPointer(strip.modelData,muteKey,position);
                }
            }
            // A mode key has a stable action identity even while the
            // separately owned mute receipt or mixer readback updates.
            // Only the actual mute gesture pins the mutable audio target.
            activationContext: !interactive ? null : fxSending ? "send"
                : fxSelecting ? "insert" : navigating ? "track"
                : Object.freeze({action:"mute",target:target,muted:strip.muted})
            onContextTriggered: context => {
                if (!interactive || context !== activationContext) return;
                if (context==="send") {
                    if (!fxClickSuppressed) bank.fxSendToggled(strip.modelData);
                } else if (context==="insert") bank.fxTwoTargetRequested(strip.modelData);
                else if (context==="track") bank.trackInspectRequested(strip.modelData);
                else toggleRequested(context.target, context.muted);
            }
            onToggleRequested: (ticket, previousMuted) => strip.toggleMute(ticket, previousMuted)
        }
        Item {
            id: bar
            objectName: "mediaDeckPx6Peak_" + strip.modelData
            anchors.horizontalCenter: parent.horizontalCenter
            width: dotDiameter
            readonly property int dotDiameter: 3
            readonly property int restingHeight: 23
            readonly property int lift: faderDeck.sharedBottomRow ? 5 : 0
            readonly property real restingTop: faderDeck.alignFxTracks && bank.fxMeterTop >= 0
                ? Math.min(0, bank.fxMeterTop - faderDeck.y) : 0
            // Lift the whole seven-dot row without moving the rail or changing its pitch.
            y: restingTop - lift
            height: restingHeight - restingTop
            readonly property int segments: 7

            Accessible.role: Accessible.Indicator
            Accessible.name: strip.label + " live signal peak"
            readonly property bool signalVisible: bank.monitoring && strip.canSet && !strip.muted
            readonly property real currentPeak: !signalVisible ? 0
                : strip.recorder && !bank.mixing ? bank.recorderPlaybackPeak : peak.currentPeak
            readonly property real peakDb: currentPeak > 0 ? 20 * Math.log10(currentPeak) : -Infinity
            readonly property int lit: peakDb < bank.meterRangeFloor ? 0 : Math.max(1,
                Math.round(segments * Math.min(1, (peakDb - bank.meterRangeFloor) / -bank.meterRangeFloor)))
            readonly property real coreDiameter: 1.8
            function dotY(index) {
                return Math.round(index * (height - dotDiameter) / (segments - 1));
            }
            function dotLit(index) { return segments - index <= lit; }

            MediaDeckMeterHash {
                id: dotHash
                objectName: "mediaDeckPx6PeakHashLayer"
                anchors.fill: bar
                z: -1
                segmentCount: bar.segments
                litCount: bar.lit
                signalVisible: bar.signalVisible
                emissionGain: 2.15
                opacity: bank.meterBrightness / 100
                segmentBox: index => Qt.rect((bar.width - bar.coreDiameter) / 2,
                    bar.dotY(bar.segments - index - 1) + (bar.dotDiameter - bar.coreDiameter) / 2 - 0.18,
                    bar.coreDiameter, bar.coreDiameter)
            }

            Repeater {
                model: bar.segments
                Rectangle {
                    required property int index
                    objectName: "mediaDeckPx6PeakSegment_" + index
                    width: bar.width
                    height: width
                    y: bar.dotY(index)
                    radius: width / 2
                    antialiasing: true
                    color: "#140e1b"
                    border.width: 0.55
                    border.color: "#66576e"
                    Rectangle {
                        objectName: "mediaDeckPx6PeakRecessLight"
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: -0.18
                        width: bar.coreDiameter
                        height: width
                        radius: width / 2
                        antialiasing: true
                        color: !bar.dotLit(index) ? "#574765" : Qt.tint("#574765",
                            Qt.alpha(dotHash.inkFor(bar.segments - 1 - index), bank.meterBrightness / 100))
                    }
                }
            }
        }

        Item {
            id: readoutRow
            parent: bank.readout
            width: parent.width
            readonly property real rowHeight: bank.screenRowHeight
            y: Math.round(strip.index * rowHeight)
            height: Math.round(rowHeight * (strip.index + 1)) - y
            visible: bank.showHardware && !bank.eqReadoutActive && height >= 8
            clip: true

            GohuText {
                id: channelInk
                objectName: "mediaDeckPx6ReadoutLabel_" + strip.modelData
                text: strip.shortLabel
                opacity: strip.canSet ? 1 : 0.64
                color: Colors.cyan
                font.pixelSize: parent.width < 30 ? 6 : 8
            }
            Loader {
                anchors.fill: parent
                active: readoutRow.visible && channelInk.visible && channelInk.text.length > 0
                sourceComponent: TextHashGlow {
                    objectName: "mediaDeckPx6ReadoutHash_" + strip.modelData
                    safeSource: channelInk
                    foregroundColor: channelInk.color
                    opacity: VisualLanguage.textHashOpacity * channelInk.opacity
                }
            }
            GohuText {
                anchors.right: parent.right
                text: strip.canSet && strip.volume >= 0 ? Math.round(strip.volume) + (parent.width >= 28 ? "%" : "") : "—"
                color: Colors.cyan
                opacity: strip.canSet ? 1 : 0.58
                font.pixelSize: parent.width < 30 ? 6 : 8
            }

        }
    }

    component LivePeak: Item {
        id: meter
        required property string desiredSerial
        required property var desiredNode
        property bool sinkMonitor: false
        property string activeSerial: ""
        property var activeNode: null
        property bool stopping: false
        property real sample: -1
        readonly property bool exact: !stopping && !!activeSerial
            && activeSerial === desiredSerial && activeNode === desiredNode
        readonly property real currentPeak: exact ? sample : -1
        onDesiredSerialChanged: Qt.callLater(sync)
        onDesiredNodeChanged: Qt.callLater(sync)
        Component.onCompleted: Qt.callLater(sync)
        function sync() {
            if (activeSerial) {
                if (!exact && !stopping) {
                    stopping = true;
                    sample = -1;
                    stale.stop();
                    process.running = false;
                }
                return;
            }
            if (!desiredSerial || !desiredNode)
                return;
            activeSerial = desiredSerial;
            activeNode = desiredNode;
            process.command = ["/usr/bin/python3", "-B", "-I",
                Quickshell.shellPath("scripts/audio/apollo_mixer_mic_peak.py"),
                sinkMonitor ? "--sink" : "--playback", activeSerial];
            process.running = true;
        }
        Timer { id: stale; interval: 500; onTriggered: meter.sample = -1 }
        Process {
            id: process
            stdout: SplitParser {
                onRead: line => {
                    if (meter.exact && /^(?:1000|[0-9]{1,3})$/.test(line)) {
                        meter.sample = Number(line) / 1000;
                        stale.restart();
                    }
                }
            }
            onExited: {
                const retarget = meter.stopping && !!meter.desiredSerial;
                meter.activeSerial = "";
                meter.activeNode = null;
                meter.stopping = false;
                meter.sample = -1;
                stale.stop();
                if (retarget)
                    Qt.callLater(meter.sync);
            }
        }
    }
}
