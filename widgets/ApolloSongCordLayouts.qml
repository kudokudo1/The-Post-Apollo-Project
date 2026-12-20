import QtQuick
import Quickshell
import Quickshell.Io
import "ApolloSongCordInventory.js" as Inventory

Scope {
    id: layouts
    property var names: []
    property var screens: Quickshell.screens
    property bool hasDefault: false
    property bool loading: worker.running
    property string notice: ""
    property var preview: null
    property var pending: null

    function perform(action, name) {
        if (loading) return false;
        preview = null;
        const packet = {action, name:name ?? ""};
        try {
            if (action.startsWith("save-") || action === "update-named")
                packet.layout = Inventory.collect(false, screens).layout;
            if (action.startsWith("preview-")) {
                const plan = Inventory.collect(true, screens);
                Object.assign(packet, {factory:plan.layout, sockets:plan.sockets, outputs:plan.outputs});
            }
        } catch(e) {
            notice = e.message;
            return false;
        }
        notice = "WORKING…";
        pending = packet;
        worker.running = true;
        return true;
    }

    function applyPreview() {
        if (loading || !preview) return false;
        try {
            const changes = Inventory.prepareApply(preview, screens);
            const count = Inventory.commitApply(changes);
            preview = null;
            notice = count ? count + (count === 1 ? " cord updated" : " cords updated")
                : "This layout is already in place";
            return true;
        } catch (e) {
            notice = e.message;
            return false;
        }
    }

    Process {
        id: worker
        command: ["/usr/bin/python3", "-B", Quickshell.shellPath("scripts/media/apollosong_cord_layouts.py")]
        stdinEnabled: true
        onStarted: worker.write(JSON.stringify(layouts.pending) + "\n")
        stdout: StdioCollector {
            id: reply
        }
        onExited: code => {
            let result;
            try { result=JSON.parse(reply.text); } catch (_) {}
            const action=layouts.pending?.action;
            layouts.pending=null;
            if (code !== 0 || !result?.ok) {
                layouts.notice=result?.error ?? "Layout storage unavailable";
            } else if (result.preview) {
                layouts.preview=result.preview;
                const plans=result.preview.cords;
                const blocked = [];
                for (const cord of plans)
                    for (const end of cord.ends)
                        if (end.status !== "ready")
                            blocked.push((end.socket ?? end.head) + " / " + end.status.replace(/-/g, " "));
                layouts.notice=plans.length + " cords • " + blocked.length + " unresolved"
                    + (blocked.length ? "\n" + blocked.join("\n") : "\nNo unresolved endpoints. Apply rechecks every cord before moving anything.");
            } else {
                layouts.names=result.names;
                layouts.hasDefault=result.hasDefault;
                layouts.notice=action === "list" ? "" : "Layout saved";
            }
        }
    }
}
