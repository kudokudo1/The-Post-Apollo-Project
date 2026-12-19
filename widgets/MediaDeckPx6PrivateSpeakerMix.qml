import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import "../services/media/MprisExactStreamSelection.js" as Exact

// This bridge can never redirect normal desktop streams. Only the private
// harness can publish the IDs of its own six mixer loopbacks.
Item {
    id: mix
    visible: false
    objectName: "mediaDeckPx6PrivateSpeakerMix"
    readonly property string runtime: Quickshell.env("PIPEWIRE_RUNTIME_DIR")
    readonly property bool requested: Quickshell.env("PA_PATCHBAY_PRIVATE") === "1"
        && Quickshell.env("POST_APOLLO_PX6_SPEAKER_MIX") === "1"
        && runtime === Quickshell.env("XDG_RUNTIME_DIR")
        && /^\/var\/tmp\/pa-patchbay\.[a-zA-Z0-9]+$/.test(runtime)
    readonly property var shortNames: ({recorder: "rec", library: "lib", radio: "rad",
                                        weather: "wx", empress: "emp", system: "sys"})
    property var manifest: ({})
    FileView {
        path: mix.requested ? mix.runtime + "/px6-speaker-mix.json" : ""
        watchChanges: mix.requested
        onFileChanged: reload()
        onLoaded: {
            try {
                const entry = JSON.parse(text());
                mix.manifest = entry.version === 1 && entry.strips ? entry.strips : {};
            } catch (_) { mix.manifest = {}; }
        }
        onLoadFailed: mix.manifest = {}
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
                    && p["node.name"] === "pa-patch-fixture-px6-" + id + "-playback"
                    && Exact.serial(p["object.serial"]) === Exact.serial(manifest[id]?.serial))
                out[channel] = n;
        }
        return out;
    }
    function nodeFor(channel) { return liveNodes[channel] ?? null; }
}

