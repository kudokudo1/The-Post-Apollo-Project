import QtQuick
import Quickshell
import Quickshell.Io

// Physical IDs and assignments are separate from the current view. No audio
// action is dispatched by this model or by selecting a different mode.
Item {
    id: patches
    objectName: "mediaDeckReceiverSourcePatches"
    visible: false
    property var connections: []
    FileView {
        path: Quickshell.shellPath("scripts/audio/media_deck_patch_sockets.json")
        onLoaded: patches.readCatalogue(text())
        onLoadFailed: patches.connections = []
    }
    function readCatalogue(raw) {
        try {
            const data = JSON.parse(raw);
            if (data.version !== 1 || !Array.isArray(data.ports) || !Array.isArray(data.visualPatches))
                throw Error("invalid catalog");
            const ports = new Map(data.ports.map(port => [port.id, port]));
            if (ports.size !== data.ports.length) throw Error("duplicate port");
            const sources = {lib: {slot: 1, label: "LIB"}, rad: {slot: 2, label: "RAD"},
                             emp: {slot: 4, label: "EMP"}};
            const used = new Set();
            const rows = [];
            for (const link of data.visualPatches) {
                const source = sources[link.source];
                const send = ports.get(link.from);
                const target = ports.get(link.to);
                const sound = link.source !== "emp";
                if (!source || !send || !target || !/^receiver:send-[1-3]$/.test(send.id)
                        || target.id !== "px6:" + link.source + (sound ? "-in" : "-control")
                        || send.direction !== (sound ? "out" : "control")
                        || target.direction !== (sound ? "in" : "control")
                        || send.signal !== (sound ? "stereo" : "stream-control")
                        || target.signal !== send.signal || used.has(send.id) || used.has(target.id))
                    throw Error("invalid patch");
                used.add(send.id);
                used.add(target.id);
                rows.push({source: link.source, from: send.id, to: target.id,
                    label: source.label, slot: source.slot, seat: Number(send.id.slice(-1)) - 1});
            }
            connections = rows.sort((a, b) => a.seat - b.seat);
        } catch (_) {
            connections = [];
        }
    }
}
