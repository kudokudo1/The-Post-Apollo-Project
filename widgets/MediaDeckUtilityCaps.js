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

// The installed piece is the function receipt. The receiving socket is only
// a physical compatibility class. No keyboard event, MIDI, host transport,
// or setting is manufactured by moving these preview-only functions.
const naturalCount=14;
const accidentals=Object.freeze([0,1,2,4,5,7,8,9,11,12]);
const dialCount=4;
const instrumentCount=utilityCount+naturalCount+accidentals.length+dialCount;
const instrumentIds=Object.freeze(["px1","px2"]);
function instrumentCaps(instrument) {
    if (!instrumentIds.includes(instrument)) return Object.freeze([]);
    const px2=instrument==="px2";
    const rows=makeCaps(px2?"op-xy":"op1").map(cap=>Object.assign({},cap,{fit:"key1",span:1}));
    for (let n=0;n<naturalCount;n++)
        rows.push({label:noteLabel(n,false,0),family:"note",action:"note",noteIndex:n,
            accidental:false,stamped:n%7===4,fit:px2?"key1":"key2",span:px2?1:2});
    for (const n of accidentals)
        rows.push({label:noteLabel(n,true,0),family:"note",action:"note",noteIndex:n,
            accidental:true,stamped:false,fit:"key-small",span:1});
    for (const [index,label] of ["CYAN","GREEN","WHITE","ORANGE"].entries())
        rows.push({label:label+" DIAL",family:"dial",action:"unrouted",inkIndex:index,
            fit:"dial",span:0});
    return Object.freeze(rows.map((cap,index)=>Object.freeze(Object.assign({},cap,{id:instrument+":"+index,origin:instrument}))));
}
const catalogue=Object.freeze({px1:instrumentCaps("px1"),px2:instrumentCaps("px2")});
function socketDefinition(instrument,index) {
    return instrumentIds.includes(instrument) && Number.isInteger(index) && index>=0
        && index<instrumentCount ? catalogue[instrument][index] : null;
}
function definition(id) {
    if (typeof id!=="string") return null;
    const parts=id.split(":");
    const row=parts.length===2 ? socketDefinition(parts[0],Number(parts[1])) : null;
    return row?.id===id ? row : null;
}
function freezeInventory(orders,held) {
    return Object.freeze({orders:Object.freeze({px1:Object.freeze(orders.px1),px2:Object.freeze(orders.px2)}),
        held:held?Object.freeze(held):null});
}
function factoryInventory() {
    return freezeInventory({px1:catalogue.px1.map(cap=>cap.id),px2:catalogue.px2.map(cap=>cap.id)},null);
}
function installedCap(state,instrument,index) {
    return socketDefinition(instrument,index) ? definition(state?.orders?.[instrument]?.[index]) : null;
}
function inventoryValid(state) {
    if (!state?.orders) return false;
    const seen=new Set();
    let empty=0;
    for(const instrument of instrumentIds) {
        const slots=state.orders[instrument];
        if (!Array.isArray(slots)||slots.length!==instrumentCount) return false;
        for(let index=0;index<instrumentCount;index++) {
            const id=slots[index];
            if (id===null) { empty++; continue; }
            const cap=definition(id);
            if (!cap||seen.has(id)||cap.fit!==socketDefinition(instrument,index).fit) return false;
            seen.add(id);
        }
    }
    const held=state.held;
    if (held) {
        const cap=definition(held.id), socket=socketDefinition(held.instrument,held.index);
        if (!cap||!socket||cap.fit!==socket.fit||seen.has(held.id)
                ||state.orders[held.instrument][held.index]!==null||empty!==1) return false;
        seen.add(held.id);
    } else if (empty) return false;
    return seen.size===instrumentCount*instrumentIds.length;
}
function canFitHeld(state,instrument,index) {
    const socket=socketDefinition(instrument,index);
    const cap=definition(state?.held?.id);
    return !!socket&&!!cap&&socket.fit===cap.fit;
}
function exchangeInstrumentCap(state,instrument,index) {
    if (!inventoryValid(state)||!socketDefinition(instrument,index)) return state;
    const old=state.orders[instrument][index], held=state.held;
    const next={px1:state.orders.px1.slice(),px2:state.orders.px2.slice()};
    if (!held) {
        if (!definition(old)) return state;
        next[instrument][index]=null;
        return freezeInventory(next,{instrument,index,id:old});
    }
    if (!canFitHeld(state,instrument,index)) return state;
    // Exact exchange: the displaced piece returns to the original empty
    // compatible source socket. No second held token or transient duplicate.
    next[held.instrument][held.index]=old;
    next[instrument][index]=held.id;
    const result=freezeInventory(next,null);
    return inventoryValid(result)?result:state;
}
function cancelInstrumentCap(state) {
    const held=state?.held;
    return held?exchangeInstrumentCap(state,held.instrument,held.index):state;
}
