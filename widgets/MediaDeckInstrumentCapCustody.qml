import QtQuick
import "MediaDeckUtilityCaps.js" as Model

// One session owner for both instruments and all loose physical tiles.
QtObject {
    id: owner
    objectName: "mediaDeckInstrumentCapCustody"
    readonly property var state: internal.inventory
    readonly property var held: state.held
    readonly property var carried: Model.definition(held?.id)
    readonly property var parked: state.parked
    // A stable membership list: a pose/carry change must never replace
    // a native Variants delegate during its implicit pointer grab.
    property var looseIds: []
    property var projectPoint: null // actual native/docked host projection
    property var workOnOutput: null
    property string activeGrabId: ""
    property var grabOriginPose: null
    property bool grabWasParked: false
    property bool pendingReclaim: false
    property var beds: ({})
    property var looseSurfaces: ({})
    function registerSurface(id,surface) {
        if(!record(id)) return false;
        const next=Object.assign({},looseSurfaces);next[id]=surface;looseSurfaces=next;return true;
    }
    function unregisterSurface(id,surface) {
        if(looseSurfaces[id]!==surface)return;
        const next=Object.assign({},looseSurfaces);delete next[id];looseSurfaces=next;
    }
    property QtObject internal: QtObject { property var inventory: Model.factoryInventory() }
    function install(next) {
        if (next===state) return false;
        internal.inventory=next;
        const ids=next.parked.map(part=>part.id).concat(next.held?.pose?[next.held.id]:[]).sort();
        if(ids.length!==looseIds.length||ids.some((id,n)=>looseIds[n]!==id))looseIds=ids;
        return true;
    }
    function record(id) { return held?.id===id ? held : parked.find(part=>part.id===id) ?? null; }
    function capAt(instrument,index) { return Model.installedCap(state,instrument,index); }
    function canFit(instrument,index) { return !activeGrabId && Model.canFitHeld(state,instrument,index); }
    function registerBed(bed) {
        const next=Object.assign({},beds); next[bed.instrumentId]=bed; beds=next;
    }
    function unregisterBed(bed) {
        if (beds[bed.instrumentId]!==bed) return;
        const next=Object.assign({},beds); delete next[bed.instrumentId]; beds=next;
    }
    function poseFor(instrument,index) {
        const bed=beds[instrument], tile=bed?.tileAt(index);
        if (!tile || !projectPoint) return null;
        const center=projectPoint(instrument,tile,tile.width/2,tile.height/2);
        const left=projectPoint(instrument,bed,0,0), right=projectPoint(instrument,bed,bed.width,bed.height);
        const a=projectPoint(instrument,tile,0,0), b=projectPoint(instrument,tile,tile.width,0);
        if (!center?.screen || !a || !b || a.screen!==b.screen) return null;
        const scale=Math.abs(b.point.x-a.point.x)/Math.max(1,tile.width);
        if (!Number.isFinite(scale)||scale<.1||scale>4) return null;
        const screen=center.screen,size=Model.portableSize(capAt(instrument,index));
        const mx=size.width*scale/2+4,my=size.height*scale/2+4;
        const rightSide=(right?.point.x??center.point.x)+mx,leftSide=(left?.point.x??center.point.x)-mx;
        const x=rightSide+mx<=screen.width ? rightSide : leftSide-mx>=0 ? leftSide
            : Math.max(mx,Math.min(screen.width-mx,center.point.x));
        const centerY=Math.max(my,Math.min(screen.height-my,center.point.y));
        const occupied=parked.filter(part=>part.pose.output===screen.name);
        function clear(y) {
            return !occupied.some(part=>{
                const other=Model.portableSize(Model.definition(part.id));
                return Math.abs(part.pose.x-x)<mx+other.width*part.pose.scale/2+2
                    && Math.abs(part.pose.y-y)<my+other.height*part.pose.scale/2+2;
            });
        }
        const stride=size.height*scale+8;
        for(let n=0;n<=Math.ceil(screen.height/Math.max(1,stride));n++) {
            for(const y of n===0?[centerY]:[centerY+n*stride,centerY-n*stride])
                if(y>=my && y<=screen.height-my && clear(y)) return {output:screen.name,x,y,scale};
        }
        return null; // no verified free side parking lane; keep existing click-only carry.
    }
    function exchange(instrument,index) {
        if (activeGrabId || pendingReclaim) return false;
        return install(Model.exchangeInstrumentCap(state,instrument,index,held?null:poseFor(instrument,index)));
    }
    function cancel() {
        if (activeGrabId) return false;
        return install(Model.cancelInstrumentCap(state));
    }
    function park(id,pose) {
        if (activeGrabId || held?.id!==id) return false;
        return install(Model.parkHeld(state,pose));
    }
    function beginGrab(id) {
        if (activeGrabId || pendingReclaim || held && held.id!==id) return false;
        grabWasParked=!held;
        if (!held && !install(Model.pickupParked(state,id))) return false;
        if (held?.id!==id || !held.pose) return false;
        grabOriginPose=held.pose; activeGrabId=id; return true;
    }
    function moveGrab(id,pose) {
        return activeGrabId===id && install(Model.moveHeld(state,id,pose));
    }
    function seatTarget(output,point) {
        if (!held || !projectPoint) return null;
        let found=null;
        for (const bed of Object.values(beds)) {
            if (!bed?.visible || !bed.enabled) continue;
            const index=bed.socketAtOutput(output,point,projectPoint);
            if (index===-2) return {blocked:true};
            if (index<0) continue;
            if (found || !Model.canFitHeld(state,bed.instrumentId,index)) return {blocked:true};
            found={instrument:bed.instrumentId,index};
        }
        return found;
    }
    function finishGrab(id,output,point,pose,allowsWorkDrop,moved) {
        if (activeGrabId!==id || held?.id!==id) return false;
        const target=moved?seatTarget(output,point):null;
        if (target && (target.blocked || !allowsWorkDrop)) {
            // Incompatible/ambiguous or closed-start work drops do not
            // cover a different key or change either socket. Return the
            // exact part to the prior loose position/custody.
            install(Model.moveHeld(state,id,grabOriginPose));
            if(grabWasParked) install(Model.parkHeld(state,grabOriginPose));
        } else if (target) install(Model.exchangeInstrumentCap(state,target.instrument,target.index));
        else if (moved) install(Model.parkHeld(state,pose));
        activeGrabId=""; grabOriginPose=null; grabWasParked=false;
        if (pendingReclaim) reclaimOnClose();
        return true;
    }
    function cancelGrab(id,pose) {
        if (activeGrabId!==id) return false;
        if (held?.id===id && Model.validPose(pose)) install(Model.parkHeld(state,pose));
        activeGrabId=""; grabOriginPose=null; grabWasParked=false;
        if (pendingReclaim) reclaimOnClose();
        return true;
    }
    function reclaimOnClose() {
        if (activeGrabId) { pendingReclaim=true; return false; }
        const next=Model.reclaimLoose(state);
        if (next===state && (state.held||state.parked.length)) { pendingReclaim=true; return false; }
        pendingReclaim=false; return install(next);
    }
    function reset() {
        if (activeGrabId) return false;
        pendingReclaim=false;
        // One assignment reclaims parked, held and installed swaps, with no
        // invocation of note, octave, lever, MIDI or other settings.
        return install(Model.factoryInventory());
    }
}
