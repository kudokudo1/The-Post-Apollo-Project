// Bounded journal overlay. All disk writes remain synchronous/atomic in QML.
// The legacy checkpoint's entry order is newest-first. Mutating an existing
// record never moves it; adding a new one prepends it.
function requireRecord(row) {
    if (!row || typeof row !== "object" || Array.isArray(row)
            || typeof row.id !== "string" || !row.id.trim())
        throw new Error("INVALID JOURNAL DELTA RECORD");
    return row;
}

function upsert(rows, record) {
    requireRecord(record);
    const input = Array.isArray(rows) ? rows : [];
    const next = input.slice();
    for (let i = 0; i < next.length; ++i) {
        if (String((next[i] || {}).id || "") === record.id) {
            next[i] = record;
            return next;
        }
    }
    next.push(record);
    return next;
}

function overlay(base, deltas, limit) {
    const list = Array.isArray(base) ? base.slice() : [];
    const changes = Array.isArray(deltas) ? deltas : [];
    const cap = Number(limit);
    if (!Number.isSafeInteger(cap) || cap < 1)
        throw new Error("INVALID JOURNAL RETENTION LIMIT");

    const seen = Object.create(null);
    for (let i = 0; i < changes.length; ++i) {
        const record = requireRecord(changes[i]);
        if (seen[record.id])
            throw new Error("DUPLICATE JOURNAL DELTA ID");
        seen[record.id] = true;
        const index = list.findIndex(function(existing) {
            return String((existing || {}).id || "") === record.id;
        });
        if (index >= 0)
            list[index] = record;
        else
            list.unshift(record);
    }
    if (list.length > cap)
        list.length = cap;
    return list;
}

function checkGeneration(value) {
    if (!Number.isSafeInteger(value) || value < 0)
        throw new Error("INVALID JOURNAL CHECKPOINT GENERATION");
    return value;
}

function readSidecar(raw, checkpointGeneration) {
    const generation = checkGeneration(checkpointGeneration);
    const source = String(raw || "").trim();
    if (!source)
        return { rows: [], stale: false, present: false };
    let parsed;
    try {
        parsed = JSON.parse(source);
    } catch (error) {
        throw new Error("MALFORMED JOURNAL DELTA JSON");
    }
    if (!parsed || parsed.deltaVersion !== 1
            || !Array.isArray(parsed.records))
        throw new Error("UNKNOWN JOURNAL DELTA FORMAT");
    const basedOn = checkGeneration(parsed.baseGeneration);
    const seen = Object.create(null);
    for (let i = 0; i < parsed.records.length; ++i) {
        const record = requireRecord(parsed.records[i]);
        if (seen[record.id])
            throw new Error("DUPLICATE JOURNAL DELTA ID");
        seen[record.id] = true;
    }
    // After a checkpoint is written, an older sidecar can remain until its
    // own atomic clear. This one-step stale overlay is already incorporated.
    if (basedOn === generation - 1)
        return { rows: [], stale: true, present: true };
    if (basedOn !== generation)
        throw new Error("JOURNAL DELTA CHECKPOINT MISMATCH");
    return { rows: parsed.records, stale: false, present: true };
}

function encodeSidecar(checkpointGeneration, rows) {
    checkGeneration(checkpointGeneration);
    const input = Array.isArray(rows) ? rows : [];
    for (let i = 0; i < input.length; ++i)
        requireRecord(input[i]);
    return JSON.stringify({
        deltaVersion: 1,
        baseGeneration: checkpointGeneration,
        records: input
    });
}


// Cache JSON for unchanged immutable operation records. Each journal mutation
// replaces its record object, so reference equality is the reuse boundary.
// The on-disk sidecar remains byte-for-byte compatible with encodeSidecar().
function encodeSidecarCached(checkpointGeneration, rows, previous) {
    const generation = checkGeneration(checkpointGeneration);
    const input = Array.isArray(rows) ? rows : [];
    const old = Array.isArray(previous) ? previous : [];
    const known = Object.create(null);
    for (let i = 0; i < old.length; ++i) {
        const item = old[i];
        if (item && typeof item.id === "string" && item.id)
            known[item.id] = item;
    }

    // Keep complete bytes identical, but build one flat QV4 string for FileView.
    const parts = ['{"deltaVersion":1,"baseGeneration":',
        JSON.stringify(generation), ',"records":['];
    const cache = [];
    let reusedCount = 0;
    for (let i = 0; i < input.length; ++i) {
        const record = requireRecord(input[i]);
        const prior = known[record.id];
        const reuse = Boolean(prior && prior.record === record
            && typeof prior.text === "string");
        const encoded = reuse ? prior.text : JSON.stringify(record);
        if (typeof encoded !== "string")
            throw new Error("INVALID JOURNAL DELTA RECORD // CANNOT SERIALIZE");
        if (i)
            parts.push(",");
        parts.push(encoded);
        cache.push({ id: record.id, record: record, text: encoded });
        if (reuse)
            reusedCount += 1;
    }

    parts.push(']}');
    return {
        text: parts.join(""),
        cache: cache,
        reusedCount: reusedCount
    };
}

// Adopt exact already-canonical record text from an acknowledged sidecar.
// Huge normal Git ref arrays dominate stringify. Their strict fixed-shape
// proof reduces the otherwise ordinary whole-document canonicality check.
function seedCanonicalCache(source, generation, records) {
    if (typeof source !== "string" || source.length < 2*1024*1024 ||
            source.length > 64*1024*1024 || !records.length)
        return [];
    const head='{"deltaVersion":1,"baseGeneration":'+generation+',"records":[';
    if (!source.startsWith(head) || !source.endsWith(']}')) return [];
    try {
        const printable='[\\x21\\x23-\\x5b\\x5d-\\x7e]+';
        const row='\\{"ref":"'+printable+'","sha":"(?:[0-9a-f]{40}|[0-9a-f]{64})","objectType":"(?:commit|tag|tree|blob)"\\}';
        // Check groups once, then prove repeated neighboring ref groups
        // by native exact-string comparison rather than more regexp work.
        const commaGroup=new RegExp("(?:"+row+",){1,64}","y");
        const lastRow=new RegExp(row+"\\]","y");
        const parts=[],cuts=[];
        let previous=0,searched=0,compact=0,search=0,known=[];
        for (;;) {
            const key=source.indexOf('"refs":[',search);
            if(key<0)break;
            if(++searched>1024)return [];
            const start=key+7;
            let cursor=start+1,finish=false;
            const blocks=[];
            while(blocks.length<256){
                const old=known[blocks.length];
                if(old&&source.startsWith(old,cursor)){
                    blocks.push(old);
                    cursor+=old.length;
                    if(old.endsWith("]")){finish=true;break;}
                    continue;
                }
                commaGroup.lastIndex=cursor;
                const group=commaGroup.exec(source);
                if(group){blocks.push(group[0]);cursor=commaGroup.lastIndex;continue;}
                lastRow.lastIndex=cursor;
                const end=lastRow.exec(source);
                if(end){blocks.push(end[0]);cursor=lastRow.lastIndex;finish=true;}
                break;
            }
            if(!finish){search=start+1;continue;}
            search=cursor;
            if(cursor-start<1024)continue;
            known=blocks;
            const unchanged=source.slice(previous,start);
            parts.push(unchanged,"[]");
            compact+=unchanged.length;
            cuts.push({at:compact,removed:cursor-start-2});
            compact+=2;
            previous=cursor;
        }
        const rest=source.length-previous;
        if(!cuts.length||compact+rest>4*1024*1024||compact+rest>source.length/4)return [];
        parts.push(source.slice(previous));
        const reduced=parts.join("");
        // Reject formatting, escaped aliases, duplicate keys, numeric-key
        // reordering and noncanonical values in the unproven remainder.
        const projection=JSON.parse(reduced);
        if (JSON.stringify(projection) !== reduced
                || projection.records.length !== records.length) return [];
        let depth=0, quoted=false, escaped=false, start=0, cutIndex=0, offset=0;
        const cache=[];
        function original(index) {
            while(cutIndex<cuts.length && cuts[cutIndex].at+2<=index)
                offset+=cuts[cutIndex++].removed;
            if(cutIndex<cuts.length && index>cuts[cutIndex].at)
                throw new Error("SIDECAR SPAN OVERLAP");
            return index+offset;
        }
        for(let i=head.length;i<reduced.length-2;i++){
            const c=reduced.charCodeAt(i);
            if(quoted){
                if(escaped)escaped=false;
                else if(c===92)escaped=true;
                else if(c===34)quoted=false;
                continue;
            }
            if(c===34){quoted=true;continue;}
            if(c===123||c===91){if(depth++===0)start=i;}
            else if(c===125||c===93){
                if(--depth===0){
                    const record=records[cache.length];
                    if (!record || projection.records[cache.length].id !== record.id) return [];
                    const lo=original(start),hi=original(i+1);
                    cache.push({id:record.id,record,text:source.slice(lo,hi)});
                }
            }
        }
        return !depth && !quoted && cache.length===records.length ? cache : [];
    }catch(error){return [];}
}
