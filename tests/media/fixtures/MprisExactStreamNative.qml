import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import "../../../services/media/MprisExactStreamSelection.js" as Exact

ShellRoot {
    id: root
    readonly property var graph: ({})
    readonly property var session: ({
        uniqueOwner: ":1.88", selection: "synthetic-mpris#1", pid: 8000,
        startTicks: "100", directAttribution: false
    })
    property var armed: null
    property string originalSerial: ""
    property int phase: 0
    property int ticks: 0
    readonly property var streamNodes: Pipewire.ready ? Pipewire.nodes.values.filter(
        node => node && node.type === PwNodeType.AudioOutStream && node.isStream) : []
    PwObjectTracker {
        objects: root.streamNodes
    }
    function snapshot(selected) {
        return {
            graphEpoch: graph, session: selected,
            nodes: streamNodes.filter(node => node.ready).map(node => ({
                kind: "audio-out-stream", node: node,
                serial: node.properties["object.serial"],
                name: String(node.properties["node.name"] || "")
            }))
        };
    }
    function fail(message) {
        console.error("MPRIS_NATIVE_STREAM_FAIL", message);
        Qt.quit();
    }
    Timer {
        running: true
        repeat: true
        interval: 40
        onTriggered: {
            if (++root.ticks > 220) { root.fail("phase timeout " + root.phase); return; }
            const now = root.snapshot(root.session);
            const alpha = now.nodes.find(row => row.name === "post-apollo-exact-alpha");
            const beta = now.nodes.find(row => row.name === "post-apollo-exact-beta");
            if (root.phase === 0 && alpha && beta) {
                if (!alpha.node.audio || !beta.node.audio || !Exact.serial(alpha.serial) ||
                    !Exact.serial(beta.serial) || alpha.serial === beta.serial ||
                    Exact.chooseDirect(now) !== null) {
                    root.fail("two distinct live PipeWire objects expected; no brokered auto"); return;
                }
                root.armed = Exact.chooseExplicit(now, alpha.node);
                const other = Exact.chooseExplicit(now, beta.node);
                if (!root.armed || !other ||
                    Exact.revalidate(now, root.armed) !== alpha.node ||
                    Exact.revalidate(now, other) !== beta.node ||
                    !Qt.colorEqual || alpha.node.audio === beta.node.audio) {
                    root.fail("explicit native object mismatch"); return;
                }
                const changed = Object.assign({}, root.session, {selection: "synthetic-mpris#2"});
                if (Exact.revalidate(root.snapshot(changed), root.armed) !== null) {
                    root.fail("selection change retained the old stream"); return;
                }
                root.originalSerial = Exact.serial(alpha.serial);
                root.phase = 1;
                console.info("MPRIS_EXACT_WAIT_REMOVE");
            } else if (root.phase === 1 && !alpha && beta) {
                if (Exact.revalidate(now, root.armed) !== null) { root.fail("removed node survived"); return; }
                root.phase = 2;
                console.info("MPRIS_EXACT_WAIT_REPLACE");
            } else if (root.phase === 2 && alpha && beta) {
                if (!Exact.serial(alpha.serial) || Exact.serial(alpha.serial) === root.originalSerial ||
                    Exact.revalidate(now, root.armed) !== null ||
                    Exact.revalidate(now, Exact.chooseExplicit(now, alpha.node)) !== alpha.node) {
                    root.fail("replacement retargeted or could not be explicitly chosen"); return;
                }
                console.info("MPRIS_EXACT_NATIVE_STREAM_PASS");
                Qt.quit();
            }
        }
    }
}
