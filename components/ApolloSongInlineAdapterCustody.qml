pragma Singleton
import QtQuick
import "ApolloSongInlineAdapterModel.js" as Model

// Shell-lifetime authority for exactly one loose switch. Cords still own all
// fitting/route decisions and must positively admit changes on both ends.
QtObject {
    id: owner
    property var state: Model.initial()
    readonly property var held: state.held
    property var live: ({})
    function registerCord(cord) {
        if (!cord?.cordId || !Model.validKind(cord.inlineAdapterKind)) return false;
        const id=cord.cordId;
        if (live[id] && live[id]!==cord) return false;
        const record=state.sockets[id];
        if (record && record.kind!==cord.inlineAdapterKind) return false;
        state=Model.register(state,id,cord.inlineAdapterKind,cord.seedInlineAdapter!==false);
        const next=Object.assign({},live); next[id]=cord; live=next;
        return true;
    }
    // An explicitly selected inventory item may enter the existing loose
    // presentation. Production creation UI is deliberately a separate owner.
    function issue(id,kind,mode,pose,cord) {
        if (live[cord?.cordId]!==cord || cord.inlineAdapterKind!==kind) return false;
        const next=Model.issue(state,id,kind,mode,pose,cord.cordId);
        if (next===state) return false;
        state=next; return true;
    }
    function unregisterCord(cord) {
        if (live[cord?.cordId]!==cord) return;
        const next=Object.assign({},live); delete next[cord.cordId]; live=next;
        // A closed/destroyed view does not discard or duplicate a held part.
        // Receipts remain keyed to their exact cord IDs for this session.
    }
    function installed(cord) { return Model.at(state,cord?.cordId); }
    function canLift(cord) { return !held && live[cord?.cordId]===cord && !!installed(cord) && cord.canChangeInlineAdapter; }
    function lift(cord,pose) {
        if (!canLift(cord)) return false;
        const next=Model.lift(state,cord.cordId,cord.inlineMode,pose);
        if (next===state) return false;
        state=next;
        cord.resetInlineAdapterMode();
        return true;
    }
    function canSeat(cord) {
        if (!held || !cord || live[cord.cordId]!==cord || !cord.canChangeInlineAdapter
                || !Model.canSeat(state,cord.cordId)
                || (cord.admitsInlineAdapterMode && !cord.admitsInlineAdapterMode(held.mode))) return false;
        if (!installed(cord)) return true;
        const source=live[held.origin];
        return !state.sockets[held.origin]?.part && (!source || (source.canReturnInlineAdapter
            && (!source.admitsInlineAdapterMode || source.admitsInlineAdapterMode(cord.inlineMode))));
    }
    function seat(cord) {
        if (!canSeat(cord)) return false;
        const carried=held, displaced=installed(cord), source=live[carried.origin];
        const displacedMode=cord.inlineMode;
        const next=Model.seat(state,cord.cordId,displacedMode);
        if (next===state) return false;
        state=next;
        if (displaced && source) source.applyInlineAdapterMode(displacedMode);
        cord.applyInlineAdapterMode(carried.mode);
        return true;
    }
    function setMode(cord,mode) {
        if (live[cord?.cordId]!==cord) return false;
        const next=Model.setMode(state,cord.cordId,mode);
        if (next===state) return false;
        state=next; return true;
    }
    function move(pose) { state=Model.move(state,pose); }
    function seatAt(output,point) {
        let found=null;
        for (const cord of Object.values(live)) {
            const box=cord?.inlineAdapterBerth;
            if (!cord || cord.sourceScreen?.name!==output || !canSeat(cord) || !box
                    || point.x<box.x || point.y<box.y || point.x>box.x+box.width || point.y>box.y+box.height) continue;
            // Ambiguous overlapping targets do not acquire a part.
            if (found) return false;
            found=cord;
        }
        return found ? seat(found) : false;
    }
}
