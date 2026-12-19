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
                                        weather: "wx", empress: "emp", system: "sys"})
    property var manifest: ({})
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
            } catch (_) { mix.manifest = {}; mix.liveManifest = false; }
        }
        onLoadFailed: { mix.manifest = {}; mix.liveManifest = false; }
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
    PwObjectTracker { objects: Object.values(mix.candidates) }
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
    function nodeFor(channel) { return liveNodes[channel] ?? null; }
}

