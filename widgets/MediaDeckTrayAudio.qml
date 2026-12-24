import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import "../services/media/AudioEndpointInventory.js" as AudioInventory

// This panel owns only the lifetime and gain of its explicitly patched monitor.
Item {
    id: audio
    visible: false
    required property var source
    required property bool presented
    property bool unsupportedMono: false
    property bool choosing: false
    property var admittedOutputs: []
    readonly property var systemPlaybackEndpoints: choosing
        ? AudioInventory.endpoints(Pipewire, PwNodeType.AudioSink) : []
    readonly property var outputs: AudioInventory.admittedOutputs(systemPlaybackEndpoints, admittedOutputs)
    PwObjectTracker { objects: audio.systemPlaybackEndpoints }
    property string outputName: ""
    property string outputSerial: ""
    property string armedSource: ""
    property string attempt: ""
    property bool ready: false
    readonly property int defaultGain: 0
    property int gain: defaultGain
    property bool muted: false
    property string failure: ""
    readonly property string eligibleSource: presented && source?.port === "px6:main-mix-out"
        && /^[a-f0-9]{32}$/.test(source?.epoch || "") ? JSON.stringify([source.wire, source.port, source.epoch]) : ""
    readonly property bool active: route.running && ready && attempt === request
    readonly property string request: eligibleSource && eligibleSource === armedSource && outputSerial
        ? JSON.stringify([eligibleSource,outputSerial]) : ""
    readonly property string status: unsupportedMono ? "MONO UNAVAILABLE" : active ? outputName : failure || (eligibleSource
        ? outputSerial ? "CONNECTING" : "CHOOSE TRAY OUTPUT" : "NO TRAY AUDIO ROUTE")
    readonly property string helper: Quickshell.shellPath("scripts/audio/tray_audio_route.py")

    function disconnect() {
        outputSerial = "";
        outputName = "";
        armedSource = "";
        gain = defaultGain;
        muted = false;
    }
    onEligibleSourceChanged: {
        if (armedSource !== eligibleSource) disconnect();
        choosing = false;
        admittedOutputs = [];
        failure = "";
    }
    function togglePicker() {
        if (choosing) { choosing = false; return; }
        if (!eligibleSource || inventory.running) return;
        failure = "";
        admittedOutputs = [];
        choosing = true;
        inventory.key = eligibleSource;
        inventory.exec(["/usr/bin/python3","-B",helper,"--outputs"]);
    }
    function choose(row) {
        if (!choosing || !eligibleSource || inventory.key !== eligibleSource) return;
        const current = outputs.filter(item => item.serial === row?.serial && item.name === row?.name);
        if (current.length !== 1 || !/^[1-9][0-9]{0,19}$/.test(current[0].serial)) return;
        choosing = false;
        if (active && armedSource === eligibleSource && outputSerial === current[0].serial) return;
        failure = "";
        gain = defaultGain;
        muted = false;
        armedSource = eligibleSource;
        outputName = current[0].name;
        outputSerial = current[0].serial;
    }
    function setGain(value) {
        if (active && Number.isInteger(value) && value >= 0 && value <= 100)
            route.write(JSON.stringify(value) + "\n");
    }
    function setMuted(value) {
        if (active && typeof value === "boolean" && value !== muted)
            route.write(JSON.stringify({mute:value}) + "\n");
    }
    function startRoute() {
        if (route.running || !request || request === attempt) return;
        const args = JSON.parse(eligibleSource);
        ready = false;
        attempt = request;
        route.exec(["/usr/bin/python3","-B",helper,args[1],args[2],outputSerial,String(defaultGain)]);
    }
    onRequestChanged: {
        if (route.running) route.running = false;
        if (!request) attempt = "";
        Qt.callLater(startRoute);
    }
    Process {
        id: inventory
        property string key: ""
        stdout: StdioCollector { id: listed }
        onExited: {
            if (!audio.choosing || key !== audio.eligibleSource) return;
            try { audio.admittedOutputs = JSON.parse(listed.text).devices || []; }
            catch (_) { audio.admittedOutputs = []; }
        }
    }
    Process {
        id: route
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                if (audio.request !== audio.attempt) return;
                let event;
                try { event = JSON.parse(line); } catch (_) { return; }
                if (event.state === "ready") audio.ready = true;
                if (event.state === "level" && Number.isInteger(event.level)) audio.gain = event.level;
                if (event.state === "mute" && typeof event.muted === "boolean") audio.muted = event.muted;
                if (event.state === "failed") audio.failure = String(event.error || "TRAY OUTPUT UNAVAILABLE");
            }
        }
        onExited: {
            const failedCurrent = audio.request && audio.attempt === audio.request;
            audio.ready = false;
            if (failedCurrent) {
                if (!audio.failure) audio.failure = "TRAY OUTPUT DISCONNECTED";
                audio.disconnect();
            } else Qt.callLater(audio.startRoute);
        }
    }
}
