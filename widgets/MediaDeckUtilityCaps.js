.pragma library

const utilityCount=32;
function makeCaps(layout) {
    const xy=layout==="op-xy";
    const cap=(label,family,action="preview")=>Object.freeze({label,family,action});
    const caps=(xy?["INST","AUX","ARR","MIX"]:["SYN","DRM","TAPE","MIX"]).map(label=>cap(label,"mode"));
    caps.push(cap("SHIFT","utility"),cap(xy?"BAR":"TEMPO","utility"));
    for (let i=1;i<=16;i++) caps.push(cap(String(i).padStart(2,"0"),"step"));
    caps.push(cap(xy?"M1":"SEQ","utility"));
    for (const label of ["REC","PLAY","STOP"]) caps.push(cap(label,"transport"));
    caps.push(cap("OCT−","octave","down"),cap("OCT+","octave","up"),cap("HOME","octave","home"));
    for (const label of (xy?["M2","M3","M4"]:["LOOP","HOLD","EDIT"])) caps.push(cap(label,"utility"));
    return Object.freeze(caps);
}
function defaultOrder() { return Object.freeze(Array.from({length:utilityCount},(_,i)=>i)); }
function takeOrSwap(order,held,index) {
    if (!Number.isInteger(index) || index<0 || index>=utilityCount || order.length!==utilityCount)
        return {order,held};
    const next=order.slice(), old=order[index];
    if (!held) {
        if (!Number.isInteger(old) || old<0 || old>=utilityCount) return {order,held};
        next[index]=null;
        return {order:Object.freeze(next),held:Object.freeze({index,id:old})};
    }
    if (order[held.index]!==null || (index!==held.index && !Number.isInteger(old))) return {order,held};
    next[held.index]=old;
    next[index]=held.id;
    return {order:Object.freeze(next),held:null};
}
function octaveAfter(cap,octave) {
    if (cap?.action==="down") return Math.max(-2,octave-1);
    if (cap?.action==="up") return Math.min(2,octave+1);
    return cap?.action==="home" ? 0 : octave;
}
function noteLabel(index,accidental,offset) {
    const notes=["F","G","A","B","C","D","E"];
    return notes[index%notes.length]+(accidental?" sharp ":"")
        +(3+Math.floor((index+3)/notes.length)+offset);
}
