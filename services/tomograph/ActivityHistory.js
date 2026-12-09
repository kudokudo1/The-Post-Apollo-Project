// Session-local, fixed-capacity owner flag transition history.
// Sequence is the ordering authority; wall time is display evidence only.
function create() {
    return { slots: new Array(256), start: 0, size: 0, sequence: 0, last: Object.create(null) };
}
function valid(id, value) {
    if (id === "voiceState") return ["IDLE","STARTING","SPEAKING","STOPPING","FAILED"].includes(value);
    return ["voiceBusy","killEnabled","snapshotLoading","miniLoading","diagnosticBusy","diagnosticFaulted","archiveBusy","workflowBusy","memoryBusy","memoryWaiting"].includes(id) && typeof value === "boolean";
}
function append(bank, id, value, atMs) {
    if (!valid(id,value) || !Number.isSafeInteger(atMs) || atMs < 0 || bank.last[id] === value) return false;
    const initial = !Object.prototype.hasOwnProperty.call(bank.last,id);
    bank.last[id] = value;
    const row = {sequence: ++bank.sequence, id, value, atMs, initial};
    if (bank.size < bank.slots.length) {
        bank.slots[(bank.start + bank.size) % bank.slots.length] = row;
        bank.size++;
    } else {
        bank.slots[bank.start] = row;
        bank.start = (bank.start + 1) % bank.slots.length;
    }
    return true;
}
function snapshot(bank) {
    const rows = [];
    for (let i = 0; i < bank.size; i++) {
        const row = bank.slots[(bank.start+i)%bank.slots.length];
        rows.push({sequence:row.sequence,id:row.id,value:row.value,atMs:row.atMs,initial:row.initial});
    }
    return rows;
}

// Physical slot mapping. A group click selects its newest retained event.
function groupEvent(bank, group) {
    if (!Number.isInteger(group) || group < 0 || group >= 64) return null;
    let newest = null;
    for (let i=group*4;i<group*4+4;i++) {
        const row=bank.slots[i];
        if(row && (!newest || row.sequence>newest.sequence)) newest=row;
    }
    return newest ? {sequence:newest.sequence,id:newest.id,value:newest.value,atMs:newest.atMs,initial:newest.initial} : null;
}

// Constant-time lookup by stable sequence, never by shifting list index.
function eventAt(bank, sequence) {
    if (!bank || !Number.isSafeInteger(sequence) || sequence < 1
            || sequence > bank.sequence || sequence <= bank.sequence-bank.size) return null;
    const row=bank.slots[(sequence-1)%bank.slots.length];
    if (!row || row.sequence!==sequence) return null;
    return {sequence:row.sequence,id:row.id,value:row.value,atMs:row.atMs,initial:row.initial};
}
function stepEvent(bank, sequence, direction) {
    if (!bank || !bank.size || (direction!==-1 && direction!==1)) return null;
    if (sequence===0) return eventAt(bank, direction<0 ? bank.sequence : bank.sequence-bank.size+1);
    if (!eventAt(bank,sequence)) return null;
    return eventAt(bank,sequence+direction);
}
