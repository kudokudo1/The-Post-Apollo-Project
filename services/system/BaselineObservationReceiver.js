// Finite baseline receiving pilot. No QML process, timer, restart or shell caller.
// One owner holds one session ticket until confirmed exit AND drained output.
.import "SystemObservationHistory.js" as History

function create(capacity, maxGapMs) {
    return {capacity:capacity,maxGapMs:maxGapMs,bank:History.create(capacity,maxGapMs,"baseline"),
        generation:0,ticket:null,phase:"idle",buffer:"",count:0,received:0,
        rejected:0,reason:"",exitSeen:false,outputDone:false};
}

function begin(owner, count) {
    if (owner.ticket !== null || !Number.isSafeInteger(count) || count < 1 || count > 600
            || owner.generation >= Number.MAX_SAFE_INTEGER) return null;
    owner.bank = History.create(owner.capacity,owner.maxGapMs,"baseline");
    owner.ticket = ++owner.generation;
    owner.phase = "running";
    owner.buffer = "";
    owner.count = count;
    owner.received = 0;
    owner.rejected = 0;
    owner.reason = "";
    owner.exitSeen = false;
    owner.outputDone = false;
    return owner.ticket;
}

function revoke(owner, ticket, reason) {
    if (owner.ticket !== ticket || owner.phase !== "running") return false;
    owner.phase = "stopping";
    owner.reason = reason === "operator" ? "operator" : "protocol";
    owner.buffer = "";
    return true;
}

function reject(owner, ticket) {
    owner.rejected += 1;
    revoke(owner,ticket,"protocol");
    return false;
}

function admit(owner, ticket, line) {
    let row;
    try { row = JSON.parse(line); } catch (e) { return reject(owner,ticket); }
    if (!row || row.schema !== 1 || row.clock !== "monotonic"
            || row.sequence !== owner.received + 1 || row.sequence > owner.count
            || !Number.isFinite(row.startMs) || row.startMs < 0
            || !Number.isFinite(row.atMs) || row.atMs < row.startMs
            || (owner.bank.lastAtMs !== null && row.startMs < owner.bank.lastAtMs)
            || !row.memory || !row.rates || !row.rates.pressurePercent)
        return reject(owner,ticket);
    const p = row.rates.pressurePercent;
    const mem = row.memory;
    const values = {cpuPercent:row.rates.cpuPercent, memoryPercent:mem.memoryPercent,
        swapPercent:mem.swapPercent, availableBytes:mem.availableBytes,
        swapActive:mem.swapActive === true ? 1 : mem.swapActive === false ? 0 : null,
        taskCreationsPerSecond:row.rates.taskCreationsPerSecond,
        cpuSomePercent:p.cpu && p.cpu.some,
        memorySomePercent:p.memory && p.memory.some, memoryFullPercent:p.memory && p.memory.full,
        ioSomePercent:p.io && p.io.some, ioFullPercent:p.io && p.io.full,
        collectorCpuMs:row.collectorCpuMs,collectorWallMs:row.collectorWallMs};
    if (!History.append(owner.bank,{sequence:row.sequence,atMs:row.atMs,
            outcome:"success",mode:null,values:values})) return reject(owner,ticket);
    owner.received += 1;
    return true;
}

// Chunk framing keeps at most 2048 UTF-16 code units of incomplete record.
// Caller must supply decoded text incrementally, not accumulate entire stdout.
function receive(owner, ticket, chunk) {
    if (owner.ticket !== ticket || owner.phase !== "running" || owner.outputDone) return false;
    if (typeof chunk !== "string" || chunk.length > 65536) return reject(owner,ticket);
    let start = 0;
    while (start < chunk.length) {
        const newline = chunk.indexOf("\n",start);
        const end = newline < 0 ? chunk.length : newline;
        if (owner.buffer.length + end - start > 2048) return reject(owner,ticket);
        owner.buffer += chunk.slice(start,end);
        if (newline < 0) break;
        const line = owner.buffer;
        owner.buffer = "";
        if (!admit(owner,ticket,line)) return false;
        start = end + 1;
    }
    return true;
}

function settle(owner, ticket) {
    if (owner.ticket !== ticket || !owner.exitSeen || !owner.outputDone) return false;
    if (!owner.reason && owner.received !== owner.count) owner.reason = "incomplete";
    owner.phase = owner.reason ? "stopped" : "complete";
    owner.ticket = null;
    owner.buffer = "";
    return true;
}

function exited(owner,ticket,code) {
    if (owner.ticket !== ticket || owner.exitSeen) return false;
    owner.exitSeen = true;
    if (code !== 0 && !owner.reason) owner.reason = "exit failure";
    settle(owner,ticket);
    return true;
}

function drained(owner,ticket) {
    if (owner.ticket !== ticket || owner.outputDone) return false;
    if (owner.buffer.length && owner.phase === "running") reject(owner,ticket);
    owner.outputDone = true;
    settle(owner,ticket);
    return true;
}

function snapshot(owner) { return History.snapshot(owner.bank); }
