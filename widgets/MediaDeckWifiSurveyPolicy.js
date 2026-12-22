.pragma library

var bands = ["auto","2.4","5","6"];
function bandOf(mhz) {
    if (mhz>=2400 && mhz<=2500) return "2.4";
    if (mhz>=4900 && mhz<5925) return "5";
    if (mhz>=5925 && mhz<=7125) return "6";
    return "unknown";
}

// nmcli terse mode escapes literal colon and backslash. An unknown
// escape or a trailing backslash is not silently reinterpreted.
function fields(line) {
    const out=[];
    let chunk="", escaped=false;
    for (const c of line) {
        if (escaped) {
            if (c!==":" && c!=="\\") return null;
            chunk+=c;
            escaped=false;
        } else if (c==="\\") escaped=true;
        else if (c===":") { out.push(chunk); chunk=""; }
        else chunk+=c;
    }
    if (escaped) return null;
    out.push(chunk);
    return out;
}
function ssidText(hex) {
    if (hex==="" || hex==="--") return {label:"Hidden network",hidden:true};
    if (!/^(?:[a-fA-F0-9]{2}){1,32}$/.test(hex)) return null;
    try {
        const plain=decodeURIComponent(hex.match(/../g).map(h=>"%"+h).join(""));
        // Preserve spaces and markup as data; QML must use PlainText.
        // Remove C0/C1 and bidi formatting to prevent deceptive labels.
        return {label:plain.replace(/[\u0000-\u001f\u007f-\u009f\u202a-\u202e\u2066-\u2069]/g,"\ufffd"),hidden:false};
    } catch (_) {
        // An SSID is bytes and may not be valid UTF-8; do not invent a name.
        return {label:"Unreadable network name",hidden:false};
    }
}
function integer(text,max,frequency) {
    const m=frequency ? /^(\d{1,6})(?: MHz)?$/.exec(text) : /^(\d{1,6})$/.exec(text);
    if (!m) return null;
    const n=Number(m[1]);
    return n<=max ? n : null;
}
function validAdapter(raw) {
    return typeof raw==="string" && /^[^\s\u0000-\u001f\u007f]{1,64}$/.test(raw);
}
function lines(text) {
    return typeof text==="string" && text.length<=262144
        ? text.split(/\r?\n/).filter(Boolean).slice(0,1024) : null;
}
function accessPoints(text) {
    const input=lines(text), rows=[];
    if (!input) return {rows,valid:false,ignored:0};
    let ignored=0;
    for (const line of input) {
        const f=fields(line);
        if (!f || f.length!==6 || !["","*","--"].includes(f[0]) || !validAdapter(f[5])) { ignored++; continue; }
        const name=ssidText(f[1]);
        if (!name) { ignored++; continue; }
        const active=f[0]==="*";
        const frequency=integer(f[3],100000,true);
        rows.push({ssid:name.label, hidden:name.hidden, adapter:f[5], channel:integer(f[2],255,false),
            frequency, signal:integer(f[4],100,false), band:bandOf(frequency), active,
            eligibility:active ? "active" : "unknown"});
    }
    return {rows,valid:input.length===0 || rows.length>0,ignored};
}
function adaptersSeen(text,rows=[]) {
    const out=new Map(), states=lines(text) ?? [];
    for (const line of states) {
        const f=fields(line);
        if (f?.length===3 && f[1]==="wifi" && validAdapter(f[0]))
            out.set(f[0],{name:f[0],state:/^[a-z ()-]{1,48}$/.test(f[2]) ? f[2] : "unknown",active:false});
    }
    for (const row of rows) {
        const d=out.get(row.adapter) ?? {name:row.adapter,state:"unknown",active:false};
        d.active=d.active || row.active;
        out.set(row.adapter,d);
    }
    return Array.from(out.values());
}
function prefer(rows,mode="auto") {
    if (!bands.includes(mode)) return {candidate:null,fallback:false};
    const usable=rows.filter(row=>row.band!=="unknown" && (!row.hidden || row.active));
    const tuned=mode==="auto" ? usable : usable.filter(row=>row.band===mode);
    const candidates=tuned.length ? tuned : usable;
    const optimum=candidates.slice().sort((a,b)=>Number(b.active)-Number(a.active)
        || (b.signal ?? -1)-(a.signal ?? -1))[0] ?? null;
    return {candidate:optimum,fallback:!!optimum && mode!=="auto" && optimum.band!==mode};
}
