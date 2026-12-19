import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import "../components"
import "../services/media/MprisExactStreamSelection.js" as Exact

Item {
    id: bank
    required property bool monitoring
    property string libraryPeer: ""
    property string radioPeer: ""
    property var empressOwner: null
    property var insetPlastic: null
    property var backend: Pipewire
    // Production uses the existing ownership-checked MPD gain command; a
    // disposable fixture can provide fake readback without touching audio.
    property Component ownedGainFactory: Component {
        ApolloMixerHifiFader { monitoring: false; visible: false }
    }

    readonly property var audioNodes: monitoring && backend?.ready === true
        ? backend.nodes.values.filter(node => node && node.isStream && node.type === PwNodeType.AudioOutStream) : []
    readonly property var libraryNodes: libraryPeer ? namedNodes("mpd.post-apollo-hifi-owned") : []
    readonly property var radioNodes: radioPeer ? namedNodes("mpd.post-apollo-hifi-radio-owned") : []
    readonly property var empressNode: empressOwner?.chosen ?? null
    readonly property var trackedNodes: backend === Pipewire
        ? [...new Set([...libraryNodes, ...radioNodes])] : []
    PwObjectTracker { objects: bank.trackedNodes }

    function namedNodes(name) {
        return audioNodes.filter(node => (node.properties?.["node.name"] || node.name) === name);
    }

    // A native MPD node can expose the process identity only through its
    // PipeWire Client. Resolve that relationship in a read-only helper.
    readonly property string proofRequest: backend === Pipewire && monitoring
        && (libraryNodes.length || radioNodes.length)
        ? JSON.stringify([libraryPeer, radioPeer, libraryNodes.map(node => [node.id, node.properties?.["object.serial"]]),
            radioNodes.map(node => [node.id, node.properties?.["object.serial"]])]) : ""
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
            Quickshell.shellPath("scripts/media/px6_native_meter_bindings.py"), libraryPeer, radioPeer]);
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
                bank.proof = {library: Exact.serial(reply.library), radio: Exact.serial(reply.radio)};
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

    readonly property var channels: monitoring ? [
        ...(libraryPeer ? ["library"] : []),
        ...(radioPeer ? ["radio"] : []),
        ...(empressNode && audioNodes.includes(empressNode) ? ["empress"] : [])
    ] : []

    GohuText {
        anchors.centerIn: parent
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        visible: bank.monitoring && bank.channels.length === 0
        text: "NO HI-FI CHANNELS CONNECTED"
        color: Colors.cyan
        font.pixelSize: 9
    }

    Column {
        anchors.fill: parent
        spacing: 7
        Repeater {
            model: bank.channels
            delegate: ChannelStrip { width: parent.width }
        }
    }

    component ChannelStrip: Item {
        id: strip
        required property string modelData
        readonly property bool empress: modelData === "empress"
        readonly property bool radio: modelData === "radio"
        readonly property string label: empress ? "EMPRESS" : radio ? "RADIO" : "LIBRARY"
        readonly property string peer: radio ? bank.radioPeer : bank.libraryPeer
        readonly property var node: empress ? bank.empressNode
            : bank.ownedNode(radio ? bank.radioNodes : bank.libraryNodes, peer, modelData)
        readonly property var audio: node?.ready ? node.audio : null
        readonly property string serial: Exact.serial(node?.properties?.["object.serial"])
        readonly property var owner: empress ? bank.empressOwner : ownedGain.item
        readonly property var ticket: empress ? owner?.ticket : owner?.epoch
        readonly property real volume: empress ? (owner?.audio?.volume ?? -0.01) * 100 : owner?.gain ?? -1
        readonly property bool canSet: bank.monitoring && (empress
            ? !!ticket && !!serial && owner?.canSetVolume === true : owner?.available === true)
        property var heldTicket: null
        property string heldPeer: ""
        property string heldSerial: ""
        objectName: "mediaDeckPx6Channel_" + modelData
        height: 48

        function requestVolume(value) {
            const next = Math.round(value);
            if (!canSet || !Number.isInteger(next)
                    || (fader.stepGestureActive
                        && (heldTicket !== ticket || heldPeer !== peer || heldSerial !== serial)))
                return;
            owner.setGain(next);
        }

        Loader {
            id: ownedGain
            active: bank.monitoring && !strip.empress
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
            desiredSerial: bank.backend === Pipewire && bank.monitoring && strip.audio?.muted === false
                ? strip.serial : ""
            desiredNode: strip.node
        }

        GohuText {
            id: name
            text: strip.label
            color: Colors.cyan
            font.pixelSize: 10
        }
        GohuText {
            anchors.right: parent.right
            text: strip.volume >= 0 ? Math.round(strip.volume) + "%" : "—"
            color: Colors.cyan
            font.pixelSize: 10
        }
        SelectorSlider {
            id: fader
            objectName: "mediaDeckPx6Fader_" + strip.modelData
            anchors { top: name.bottom; left: parent.left; right: parent.right; bottom: bar.top }
            insetPlastic: bank.insetPlastic
            selectorProfile: "step"
            horizontalLayout: true
            responsiveHardware: true
            minimumValue: 0
            maximumValue: strip.empress ? Math.max(100, Math.ceil(strip.volume)) : 100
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
        Row {
            id: bar
            objectName: "mediaDeckPx6Peak_" + strip.modelData
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: 5
            spacing: 2
            Accessible.role: Accessible.Indicator
            Accessible.name: strip.label + " live signal peak"
            readonly property real currentPeak: peak.currentPeak
            readonly property int lit: currentPeak <= 0 ? 0 : Math.max(1, Math.round(12 *
                Math.max(0, Math.min(1, (42 + 20 * Math.log10(currentPeak)) / 42))))
            Repeater {
                model: 12
                Rectangle {
                    required property int index
                    width: Math.max(1, (bar.width - 22) / 12)
                    height: bar.height
                    radius: 1
                    color: index >= bar.lit ? "#31213a"
                        : index === 11 && bar.currentPeak >= .985 ? Colors.red : Colors.omnitrix
                }
            }
        }
    }

    component LivePeak: Item {
        id: meter
        required property string desiredSerial
        required property var desiredNode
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
                Quickshell.shellPath("scripts/audio/apollo_mixer_mic_peak.py"), "--playback", activeSerial];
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
