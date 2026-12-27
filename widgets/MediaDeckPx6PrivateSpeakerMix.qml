import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import "../services/media/MprisExactStreamSelection.js" as Exact

// Only the explicit PX-6 session and the test harness publish owned loopback IDs.
// Normal SYS keeps its legacy desktop control unless an owner is present.
Item {
    id: mix
    visible: false
    property bool monitoring: true
    objectName: "mediaDeckPx6PrivateSpeakerMix"
    readonly property string runtime: Quickshell.env("PIPEWIRE_RUNTIME_DIR")
    readonly property bool privateFixture: Quickshell.env("PA_PATCHBAY_PRIVATE") === "1"
        && Quickshell.env("POST_APOLLO_PX6_SPEAKER_MIX") === "1"
        && runtime === Quickshell.env("XDG_RUNTIME_DIR")
        && /^\/var\/tmp\/pa-patchbay\.[a-zA-Z0-9]+$/.test(runtime)
    readonly property string userRuntime: Quickshell.env("XDG_RUNTIME_DIR")
    readonly property string prefix: privateFixture ? "pa-patch-fixture-px6-" : "post-apollo-px6-"
    readonly property bool requested: privateFixture || liveManifest
    property bool liveManifest: false
    readonly property var shortNames: ({recorder: "rec", library: "lib", radio: "rad",
                                        weather: "wx", empress: "emp", system: "sys", patch: "patch"})
    property var manifest: ({})
    property var recInputTicket: null
    property string outputSerial: ""
    property var manifestOutputs: ({})
    property var masterReceipt: null
    FileView {
        id: manifestFile
        path: mix.privateFixture ? mix.runtime + "/px6-speaker-mix.json"
             : /^\/run\/user\/[1-9][0-9]*$/.test(mix.userRuntime) ? mix.userRuntime + "/post-apollo-px6/mix.json" : ""
        watchChanges: path !== ""
        onFileChanged: reload()
        onLoaded: {
            try {
                const entry = JSON.parse(text());
                const own = entry.version === 1 && entry.prefix === mix.prefix && !!entry.strips;
                mix.liveManifest = own && !mix.privateFixture && !!Exact.serial(entry.output);
                mix.manifest = own ? entry.strips : {};
                mix.recInputTicket = own ? entry.inputs?.rec ?? null : null;
                mix.manifestOutputs = own ? entry.audioOutputs || {} : {};
                mix.masterReceipt = own ? entry.master ?? null : null;
                mix.outputSerial = own ? Exact.serial(entry.output) : "";
            } catch (_) { mix.manifest = {}; mix.liveManifest = false; mix.recInputTicket = null; mix.manifestOutputs = {}; mix.masterReceipt = null; mix.outputSerial = ""; }
        }
        onLoadFailed: { mix.manifest = {}; mix.liveManifest = false; mix.recInputTicket = null; mix.manifestOutputs = {}; mix.masterReceipt = null; mix.outputSerial = ""; }
    }
    // Some file watchers only begin watching after a nonexistent parent
    // is created. Retry only while the sidecar is actually being used.
    Timer {
        interval: 1000
        running: mix.monitoring && !mix.privateFixture && !mix.liveManifest && manifestFile.path !== ""
        repeat: true
        onTriggered: manifestFile.reload()
    }
    readonly property var candidates: {
        if (!requested || !Pipewire.ready) return {};
        const out = {};
        for (const channel of Object.keys(shortNames)) {
            const ticket = manifest[shortNames[channel]];
            if (!Exact.serial(ticket?.serial) || !Number.isInteger(ticket?.id)) continue;
            const entries = Pipewire.nodes.values.filter(n => n && n.id === ticket.id
                && n.isStream && n.type === PwNodeType.AudioOutStream);
            if (entries.length === 1) out[channel] = entries[0];
        }
        return out;
    }
    readonly property var routeSinks: requested && outputSerial && Pipewire.ready
        ? Pipewire.nodes.values.filter(n => n && !n.isStream && n.type === PwNodeType.AudioSink) : []
    PwObjectTracker { objects: Object.values(mix.candidates).concat(mix.routeSinks) }
    readonly property var exactRecorderInput: {
        const ticket = recInputTicket;
        const serial = Exact.serial(ticket?.serial);
        const output = routeSinks.filter(n => n.ready
            && Exact.serial(n.properties?.["object.serial"]) === outputSerial);
        if (!serial || !Number.isInteger(ticket?.id) || !nodeFor("recorder") || output.length !== 1)
            return null;
        const name = prefix + "rec";
        const inputs = routeSinks.filter(n => n.ready && n.id === ticket.id
            && n.properties?.["media.class"] === "Audio/Sink"
            && n.properties?.["node.name"] === name
            && Exact.serial(n.properties?.["object.serial"]) === serial);
        if (inputs.length !== 1 || inputs[0] === output[0]) return null;
        return {deviceId:name, key:JSON.stringify([serial, ticket.id, outputSerial, output[0].id])};
    }
    readonly property var liveNodes: {
        const out = {};
        for (const channel of Object.keys(candidates)) {
            const n = candidates[channel], id = shortNames[channel];
            const p = n?.properties;
            if (n?.ready && p?.["media.class"] === "Stream/Output/Audio"
                    && p["node.name"] === mix.prefix + id + "-playback"
                    && Exact.serial(p["object.serial"]) === Exact.serial(manifest[id]?.serial))
                out[channel] = n;
        }
        return out;
    }
    function audioOutputEpoch(id) {
        const row = manifestOutputs[id];
        if (!requested || !/^[a-f0-9]{32}$/.test(row?.epoch || "")
                || row.kind !== "stereo-sink-monitor" || !Exact.serial(row.serial)
                || Object.keys(shortNames).some(key => key !== "patch" && !liveNodes[key])) return "";
        const nodes = routeSinks.filter(n => n.ready && n.id === row.id
            && Exact.serial(n.properties?.["object.serial"]) === Exact.serial(row.serial)
            && n.properties?.["node.name"] === row.name);
        return nodes.length === 1 ? row.epoch : "";
    }
    readonly property string patchTicket: {
        const n = liveNodes.patch;
        const outputs = routeSinks.filter(s => s.ready
            && Exact.serial(s.properties?.["object.serial"]) === outputSerial);
        return n && requested && Exact.serial(outputSerial) && outputs.length === 1
            ? JSON.stringify([n.id, Exact.serial(n.properties?.["object.serial"]), outputSerial]) : "";
    }
    // The old raw sum-sink monitor ignores normal sink volume. Only a
    // newly attested master-monitor-volume capability is safe to expose.
    readonly property var masterNode: {
        const row="px6:main-mix-out", port=manifestOutputs[row], proof=masterReceipt;
        if (!requested || proof?.kind!=="main-monitor-volume" || proof.epoch!==audioOutputEpoch(row)
                || !proof.epoch || proof.id!==port?.id || Exact.serial(proof.serial)!==Exact.serial(port?.serial)
                || Object.keys(shortNames).some(key=>!liveNodes[key])) return null;
        const output=routeSinks.filter(n=>n.ready && Exact.serial(n.properties?.["object.serial"])===outputSerial);
        const matches=routeSinks.filter(n=>n.ready && n.id===proof.id
            && n.properties?.["media.class"]==="Audio/Sink" && n.properties?.["node.name"]===prefix+"speaker"
            && Exact.serial(n.properties?.["object.serial"])===Exact.serial(proof.serial)
            && [true,"true"].includes(n.properties?.["monitor.channel-volumes"]));
        return output.length===1 && matches.length===1 && matches[0]!==output[0] ? matches[0] : null;
    }
    readonly property string masterTicket: masterNode && outputSerial
        ? JSON.stringify([masterReceipt.epoch,masterNode.id,Exact.serial(masterReceipt.serial),outputSerial]) : ""
    readonly property bool masterAvailable: !!masterTicket && Number.isFinite(masterNode?.audio?.volume)
        && masterNode.audio.volume>=0
    readonly property real masterVolume: masterAvailable ? masterNode.audio.volume : -1
    function requestMasterVolume(value, ticket=masterTicket) {
        if (!masterAvailable || ticket!==masterTicket || typeof value!=="number" || !Number.isFinite(value)
                || value<0 || value>1) return false;
        // The exact virtual sum only, not the physical or default sink.
        masterNode.audio.volume=value;
        return true;
    }
    function nodeFor(channel) { return liveNodes[channel] ?? null; }
}

