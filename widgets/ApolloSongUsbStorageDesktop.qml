pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// Distinct live, read-only device roster, not persisted/user-spawned gear.
// Shell arms it after the ordinary rails submit their first content frames.
Scope {
    id: observer
    property bool observing: false
    property var output: null
    property bool workingMode: false
    property var registry: null
    property var units: []
    property bool inventoryKnown: false
    readonly property var visualWindows: surfaces.instances
    readonly property var rearRows: visualWindows.map(window=>window.rearPort).filter(row=>!!row)
    function markUnknown() {
        inventoryKnown=false;
        for (const unit of units) { unit.mountState="unknown"; unit.presentKnown=false; }
    }
    function origin(index, placed) {
        const cols=Math.max(1,Math.floor(((output?.width ?? 800)-60)/98));
        const rows=Math.max(1,Math.floor(((output?.height ?? 600)-158)/103));
        for (let i=0;i<cols*rows;i++) {
            const p=Qt.point(48+i%cols*98,92+Math.floor(i/cols)*103);
            if (!placed.some(unit=>Math.abs(unit.position.x-p.x)<75 && Math.abs(unit.position.y-p.y)<96)) return p;
        }
        return Qt.point(48+index%cols*98,92+Math.floor(index/cols)*103);
    }
    function accept(packet) {
        if (!packet || packet.version !== 1 || packet.ok !== true || !Array.isArray(packet.devices)
                || packet.devices.length > 64) { markUnknown(); return false; }
        const ids=new Set();
        if (!packet.devices.every(row=>row && typeof row.id === "string" && /^[a-f0-9]{64}$/.test(row.id)
            && ["mounted","unmounted","unknown"].includes(row.mountState)
            && !ids.has(row.id) && !!ids.add(row.id))) { markUnknown(); return false; }
        const before=units;
        const next=before.filter(unit=>ids.has(unit.deviceId));
        const created=[];
        for (const row of packet.devices) {
            let unit=next.find(p=>p.deviceId===row.id);
            if (!unit) {
                unit=device.createObject(observer,{deviceId:row.id,position:origin(next.length,next)});
                if (!unit) {
                    for (const staged of created) staged.destroy();
                    markUnknown(); return false;
                }
                created.push(unit);
                next.push(unit);
            }
            unit.mountState=row.mountState;
            unit.presentKnown=true;
        }
        for (const window of visualWindows) if (!ids.has(window.unit.deviceId)) window.retireRear();
        // A full replay refreshes mount/presence in place. Do not replace
        // the model or its native windows for an unchanged exact roster.
        if (next.length!==before.length || next.some((unit,i)=>unit!==before[i])) units=next;
        inventoryKnown=true;
        for (const unit of before) if (!ids.has(unit.deviceId)) unit.destroy();
        return true;
    }
    Component {
        id: device
        ApolloSongPortableUsbState {
            observedDevice:true
            output:observer.output
        }
    }
    Variants {
        id: surfaces
        model: observer.units
        ApolloSongPortableUsbStorage {
            required property var modelData
            unit: modelData
            workingMode: observer.workingMode
            registry: observer.registry
        }
    }
    onObservingChanged: {
        if (observing) restart.start();
        else { restart.stop(); worker.running=false; markUnknown(); }
    }
    Component.onCompleted: if (observing) restart.start()
    Timer { id: restart; interval: 1000; onTriggered: if (observer.observing) worker.running=true }
    Process {
        id: worker
        running: false
        command: ["python3","-B","-I",Quickshell.shellPath("services/media/UsbStorageInventory.py"),"--watch"]
        stdout: SplitParser {
            onRead: data=>{
                try { observer.accept(JSON.parse(data)); }
                catch (_) { observer.markUnknown(); }
            }
        }
        onExited: {
            observer.markUnknown();
            if (observer.observing) { restart.interval=15000; restart.start(); }
        }
    }
}
