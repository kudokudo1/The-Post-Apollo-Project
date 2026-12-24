import QtQuick
import Quickshell
import Quickshell.Io
import "ApolloSongCordInventory.js" as Inventory

Scope {
    id: layouts
    property var names: []
    property var screens: Quickshell.screens
    property bool hasDefault: false
    property var gearWorkspace: null
    property bool restoreMyDefaultAtStartup: false
    // The shell can use its submitted-rail coordinator to arm this
    // optional restore. Standalone callers keep their prior schedule.
    property bool startupAfterRails: false
    property bool startupArmed: false
    readonly property double startupCreatedAt: Date.now()
    signal startupReadStarted()
    property string startupNotice: ""
    property var startupCandidate: null
    property int startupWaits: 0
    property bool startupCancelled: false
    property bool startupSettling: false
    function armStartupRestore() {
        if (!restoreMyDefaultAtStartup || startupArmed || startupCancelled) return false;
        startupArmed=true;
        console.info("WIDGET_LIFECYCLE // apollosong-cords // restore-armed // ms="+(Date.now()-startupCreatedAt));
        startupRead.start();
        return true;
    }
    Component.onCompleted: if (!startupAfterRails) armStartupRestore()
    property var rosterTransaction: null
    property int rosterWaits: 0
    property var rosterAdded: []
    property bool rosterAttached: false
    property bool loading: worker.running || !!rosterTransaction
    property string notice: ""
    property var preview: null
    property var pending: null

    function perform(action, name) {
        if (loading) return false;
        startupCancelled = true;
        startupRead.stop();
        startupCheck.stop();
        startupCandidate = null;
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
        // Named/default layouts must not pull explicit desktop gear back in.
        preview=Object.assign({},preview,{cords:preview.cords
            .filter(cord=>!gearWorkspace?.ownsDesktop?.(cord.id))});
        try {
            const roster = Inventory.planRoster(preview, screens);
            if (roster) {
                if (roster.attached && gearWorkspace?.attachedRestoreSafe !== true)
                    throw Error("Attached restores require idle audio. Nothing moved.");
                rosterTransaction = gearWorkspace?.beginLooseRoster(roster,screens) ?? null;
                if (!rosterTransaction) throw Error("A saved socket is occupied, protected, or unavailable; nothing moved");
                rosterWaits=0;
                rosterAdded=roster.add.map(cord => cord.id);
                rosterAttached=roster.attached;
                notice="RESTORING CORDS…";
                settlement.start();
                return true;
            }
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

    // Protected stock must already match. Attached additions are limited to
    // exact passive idle-audio reservations. No monitor substitution, gear
    // creation after a user action, or writes to the saved store.
    Timer {
        id: startupRead
        interval: 600
        onTriggered: if (!layouts.startupCancelled && !layouts.loading) {
            layouts.pending={action:"read-startup"};
            worker.running=true;
        }
    }
    Timer {
        id: startupCheck
        interval: 250
        repeat: true
        onTriggered: {
            if (layouts.startupCancelled || !layouts.startupCandidate) { stop(); return; }
            const target = {visualOnly:true, cords:layouts.startupCandidate.cords
                .filter(c=>!layouts.gearWorkspace?.ownsDesktop?.(c.id)).map(c => Object.assign({},c,{
                ends:c.ends.map(e => Object.assign({},e,{status:"ready"}))
            }))};
            try {
                if (layouts.gearWorkspace?.activeGearPlaced)
                    throw Error("Gear was already placed");
                const roster=Inventory.planRoster(target,layouts.screens);
                if (!roster) {
                    if (Inventory.prepareApply(target,layouts.screens).length)
                        throw Error("Exact saved stock contacts aren't ready");
                    stop();
                    layouts.startupCandidate=null;
                    return;
                }
                layouts.preview=target;
                layouts.startupSettling=true;
                if (!layouts.applyPreview()) throw Error(layouts.notice);
                layouts.startupCandidate=null;
                stop();
            } catch (_) {
                if (layouts.startupSettling) {
                    layouts.startupSettling=false;
                    layouts.preview=null;
                    layouts.notice="";
                }
                if (++layouts.startupWaits >= 48) {
                    stop();
                    layouts.startupCandidate=null;
                    layouts.startupNotice="My Default could not be restored exactly. Startup layout kept.";
                }
            }
        }
    }

    Timer {
        id: settlement
        interval: 50
        repeat: true
        onTriggered: {
            const safe = !layouts.rosterAttached || layouts.gearWorkspace?.attachedRestoreSafe === true;
            const done = safe && Inventory.rosterMatches(layouts.preview, layouts.screens, layouts.rosterAdded);
            if (!done && safe && ++layouts.rosterWaits < 24) return;
            stop();
            layouts.rosterTransaction.finish(done);
            layouts.rosterTransaction=null;
            layouts.rosterAdded=[];
            layouts.rosterAttached=false;
            layouts.notice=done ? "Cable roster restored" : "Could not restore the exact roster; layout was rolled back";
            if (layouts.startupSettling) {
                layouts.startupSettling=false;
                layouts.startupNotice=done ? "My Default restored" : "My Default could not be restored exactly. Startup layout kept.";
                layouts.notice="";
                layouts.preview=null;
            } else if (done) layouts.preview=null;
        }
    }

    Process {
        id: worker
        command: ["/usr/bin/python3", "-B", Quickshell.shellPath("scripts/media/apollosong_cord_layouts.py")]
        stdinEnabled: true
        onStarted: {
            if (layouts.pending?.action==="read-startup") {
                console.info("WIDGET_LIFECYCLE // apollosong-cords // restore-read // ms="+(Date.now()-layouts.startupCreatedAt));
                layouts.startupReadStarted();
            }
            worker.write(JSON.stringify(layouts.pending) + "\n");
        }
        stdout: StdioCollector {
            id: reply
        }
        onExited: code => {
            let result;
            try { result=JSON.parse(reply.text); } catch (_) {}
            const action=layouts.pending?.action;
            layouts.pending=null;
            if (action === "read-startup") {
                if (layouts.startupCancelled) return;
                if (code !== 0 || !result?.ok)
                    layouts.startupNotice="My Default unavailable. Startup layout kept.";
                else if (result.startupLayout) {
                    layouts.startupCandidate=result.startupLayout;
                    layouts.startupWaits=0;
                    startupCheck.start();
                }
            } else if (code !== 0 || !result?.ok) {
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
