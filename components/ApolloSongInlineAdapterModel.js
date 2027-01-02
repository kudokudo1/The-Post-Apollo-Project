// A cord is a socket; a switch is a typed, movable receipt. This state is
// shell-session only and deliberately contains no port or route authority.
function validKind(kind) { return kind === "analog-mode" || kind === "hdmi-direction" || kind === "analog-direction" || kind === "rca-direction"; }
function validMode(kind,mode) {
    return kind === "analog-mode" ? mode === "stereo" || mode === "mono"
        : (kind === "hdmi-direction" || kind === "analog-direction" || kind === "rca-direction") && (mode === "in" || mode === "out");
}
function initial() { return Object.freeze({sockets:Object.freeze({}),held:null,issued:Object.freeze([])}); }
function next(state,sockets,held) { return Object.freeze({sockets:Object.freeze(sockets),held,issued:state.issued}); }
function register(state,id,kind,seed = true) {
    if (!id || !validKind(kind) || Object.prototype.hasOwnProperty.call(state.sockets,id)) return state;
    const sockets=Object.assign({},state.sockets);
    sockets[id]=Object.freeze({kind,part:seed ? Object.freeze({id:id+":inline-adapter",kind,mode:null}) : null});
    return next(state,sockets,state.held);
}
// Explicit inventory admission only. No creation during registration, fitting,
// or view recreation for a bare berth. A previously issued ID is never minted again.
function issue(state,id,kind,mode,pose,origin) {
    if (state.held || !id || id.endsWith(":inline-adapter") || !validKind(kind) || !validMode(kind,mode)
        || state.sockets[origin]?.kind!==kind || at(state,origin)
        || !pose?.output || !Number.isFinite(pose.x) || !Number.isFinite(pose.y)
        || Object.values(state.sockets).some(s=>s.part?.id===id)
        || state.issued?.includes(id)) return state;
    const part=Object.freeze({id,kind,mode});
    return Object.freeze({sockets:state.sockets,issued:Object.freeze([...(state.issued??[]),id]),
        held:Object.freeze({part,mode,origin,pose:Object.freeze(pose)})});
}
function at(state,id) { return state.sockets[id]?.part ?? null; }
function lift(state,id,mode,pose) {
    const part=at(state,id);
    if (state.held || !part || !validMode(part.kind,mode) || !pose?.output
        || !Number.isFinite(pose.x) || !Number.isFinite(pose.y)) return state;
    const sockets=Object.assign({},state.sockets);
    sockets[id]=Object.freeze({kind:part.kind,part:null});
    return next(state,sockets,Object.freeze({part,mode,origin:id,pose:Object.freeze(pose)}));
}
function move(state,pose) {
    if (!state.held || pose?.output!==state.held.pose.output || !Number.isFinite(pose.x) || !Number.isFinite(pose.y)) return state;
    return next(state,state.sockets,Object.freeze(Object.assign({},state.held,{pose:Object.freeze(pose)})));
}
function canSeat(state,id) {
    return !!state.held && state.sockets[id]?.kind===state.held.part.kind;
}
function setMode(state,id,mode) {
    const part=at(state,id);
    if (!part || !validMode(part.kind,mode) || part.mode===mode) return state;
    const sockets=Object.assign({},state.sockets);
    sockets[id]=Object.freeze({kind:part.kind,part:Object.freeze(Object.assign({},part,{mode}))});
    return next(state,sockets,state.held);
}
function seat(state,id,displacedMode) {
    if (!canSeat(state,id)) return state;
    const sockets=Object.assign({},state.sockets), held=state.held, displaced=at(state,id);
    // Displaced compatible part returns to the just-vacated origin; there is
    // exactly one loose receipt and no duplicate or hidden extra switch.
    if (displaced) {
        if (id===held.origin || sockets[held.origin]?.part || sockets[held.origin]?.kind!==displaced.kind) return state;
        if (!validMode(displaced.kind,displacedMode)) return state;
        sockets[held.origin]=Object.freeze({kind:displaced.kind,part:Object.freeze(Object.assign({},displaced,{mode:displacedMode}))});
    }
    sockets[id]=Object.freeze({kind:held.part.kind,part:Object.freeze(Object.assign({},held.part,{mode:held.mode}))});
    return next(state,sockets,null);
}
