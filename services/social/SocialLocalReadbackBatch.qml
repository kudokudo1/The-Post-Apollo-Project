import QtQuick
import "../../components"

// Correlation only, never performs a read or writes anything. The caller
// owns existing admission and the exact current source roster.
QtObject {
    id: batch
    property var currentOwners:[]
    property var expectedOwners:[]
    property var receipts:[]
    property bool assembling:false
    property RepeatOperationLifecycle lifecycle: RepeatOperationLifecycle {}
    readonly property string phase:lifecycle.phase
    readonly property real progress:lifecycle.progress
    readonly property bool busy:lifecycle.busy
    readonly property var witness:receipts.map(row=>({
        owner:row.owner, life:row.owner?.readbackLifecycle ?? null,
        generation:row.owner?.readbackLifecycle?.generation ?? -1,
        phase:row.owner?.readbackLifecycle?.phase ?? "unavailable"
    }))
    function begin(owners) {
        if (busy || !Array.isArray(owners) || !owners.length) return false;
        expectedOwners=owners.slice();
        receipts=[];
        assembling=true;
        return lifecycle.begin("local-readback-batch")!==null;
    }
    function record(owner,accepted) {
        if (!assembling || receipts.length>=expectedOwners.length
                || expectedOwners[receipts.length]!==owner) return false;
        const life=accepted ? owner?.readbackLifecycle : null;
        receipts=[...receipts,{owner,accepted:accepted===true,
            life:life ?? null,generation:life?.generation ?? -1}];
        return true;
    }
    function seal() {
        if (!assembling) return;
        assembling=false;
        check();
    }
    function check() {
        if (!busy || assembling) return;
        const ticket=lifecycle.ticket;
        if (currentOwners.length!==expectedOwners.length
                || currentOwners.some((owner,i)=>owner!==expectedOwners[i])
                || receipts.length!==expectedOwners.length) {
            lifecycle.invalidate(ticket); return;
        }
        let settled=0, failures=0, cancelled=false;
        for (let i=0;i<receipts.length;i++) {
            const row=receipts[i], observed=witness[i];
            if (!row.accepted || !row.life || row.generation<1) { failures++; continue; }
            if (observed.life!==row.life || observed.generation!==row.generation) {
                lifecycle.invalidate(ticket); return;
            }
            if (observed.phase==="running") continue;
            if (!["success","failure","cancelled"].includes(observed.phase)) {
                lifecycle.invalidate(ticket); return;
            }
            settled++;
            if (observed.phase==="cancelled") cancelled=true;
            else if (observed.phase==="failure") failures++;
        }
        const admitted=receipts.filter(row=>row.accepted && row.life && row.generation>0).length;
        lifecycle.advance(ticket,settled/expectedOwners.length);
        if (settled!==admitted) return;
        lifecycle.complete(ticket,cancelled?"cancelled":failures?"failure":"success");
    }
    onWitnessChanged: if (busy && !assembling) check()
    onCurrentOwnersChanged: if (busy && !assembling) check()
}
