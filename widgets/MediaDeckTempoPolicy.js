.pragma library

// Pure musical clock state. The owner supplies Quickshell's native monotonic
// elapsed milliseconds; no wall time, sound, MIDI, render or process clock.
function initial() {
    return {bpm:120,running:false,anchorMs:0,anchorBeat:0,lastTapMs:-1,tapIntervals:[]};
}
function validTime(now) { return typeof now==="number"&&Number.isFinite(now)&&now>=0; }
function bpmValue(value) {
    return Number.isFinite(value)?Math.max(40,Math.min(400,Math.round(value))):null;
}
function position(state,now) {
    if (!state.running || !validTime(now))return 0;
    return state.anchorBeat+Math.max(0,now-state.anchorMs)*state.bpm/60000;
}
function snapshot(state,now) {
    const beat=position(state,now),index=Math.floor(beat),phase=beat-index;
    return {bpm:state.bpm,running:state.running,beat:index,phase,
        beatInBar:index%4,pulse:state.running&&phase<Math.min(.25,state.bpm/60000*100)};
}
function setBpm(state,value,now) {
    const bpm=bpmValue(value);
    if(bpm===null||!validTime(now)||bpm===state.bpm)return state;
    return Object.assign({},state,{bpm,anchorBeat:position(state,now),anchorMs:now});
}
function toggle(state,now) {
    if(!validTime(now))return state;
    return Object.assign({},state,{running:!state.running,anchorBeat:0,anchorMs:now});
}
function restart(state,now) {
    if(!validTime(now))return state;
    return Object.assign({},state,{anchorBeat:0,anchorMs:now});
}
function tap(state,now) {
    if(!validTime(now))return state;
    const elapsed=now-state.lastTapMs;
    if(state.lastTapMs<0||elapsed<150||elapsed>1500)
        return Object.assign({},state,{lastTapMs:now,tapIntervals:[]});
    const intervals=[...state.tapIntervals,elapsed].slice(-4);
    const avg=intervals.reduce((a,b)=>a+b,0)/intervals.length;
    return Object.assign({},setBpm(state,60000/avg,now),{lastTapMs:now,tapIntervals:intervals});
}
