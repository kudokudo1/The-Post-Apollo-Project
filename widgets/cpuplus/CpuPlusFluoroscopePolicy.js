.pragma library

// Presentation-only projection of already-authorized CPU++ owner observations.
function result(label, value, state, metric) {
    return {label:label, value:value || "", state:state || "unverified",
            evidence:state !== undefined && state !== "unverified", metric:metric || ""}
}
function knownNumber(value) {
    return typeof value === "number" && Number.isFinite(value) && value >= 0
}
function metricKey(id) {
    const keys={"system:cpu":"cpuPercent","system:memory":"memoryPercent",
                "system:swap":"swapPercent","system:rootfs":"rootStoragePercent"}
    return keys[id] || ""
}
function selected(result,entry,kind) {
    if (entry && typeof entry.id === "string" && entry.id && entry.id.length<=160) {
        result.selectedKind=kind;
        result.selectedId=entry.id;
    }
    return result;
}
function system(entry, fallback) {
    if (!entry) return result(fallback || "SYS")
    const tag=String(entry.category || fallback || "SYS").toUpperCase()
    const key=metricKey(entry.id)
    if (key && knownNumber(entry.usage) && entry.usage <= 100)
        return result(tag, Math.round(entry.usage*10)/10 + "%", "live", key)
    const text=String(entry.metric || entry.secondary || "").trim()
    const dynamic=entry.id?.startsWith("system:gpu:")?"gpu"
        :entry.id?.startsWith("system:disk:")?"disk"
        :entry.id?.startsWith("system:net:")?"network":"";
    const projected=!text || /N\/A|UNAVAILABLE|UNKNOWN|UNSET|WAITING/i.test(text)
        ? result(tag) : result(tag,text,"live","");
    return dynamic ? selected(projected,entry,dynamic) : projected
}
function plan(mode, memory, count, entry, overviewCpu, thermalSubMode, systemSubMode, network) {
    if (memory) {
        const tag=memory.diagnosticSubject === "SWAP" ? "SWAP" : "MEM"
        const badge=String(memory.scanBadge || "")
        if (!badge || badge === "UNAVAILABLE") return result(tag)
        if (badge === "SCANNING" || badge === "RESCANNING")
            return result(tag,badge,"scanning")
        if (badge.startsWith("LIVE")) return result(tag,badge,"live",tag==="SWAP"?"swapPercent":"memoryPercent")
        return result(tag,badge,"stalled")
    }
    if (mode===0) return system(overviewCpu,"CPU")
    if (mode===1)
        return knownNumber(count) && Number.isInteger(count)
            ? result("KILL",String(count)+" SHOWN","live") : result("KILL")
    if (mode===2) {
        const fan=thermalSubMode===1
        if (!entry) return result(fan?"FAN":"TEMP")
        if (fan && entry.rpmAvailable !== false && entry.rpmReadAvailable !== false && knownNumber(entry.rpm))
            return selected(result("FAN",Math.round(entry.rpm)+" RPM","live"),entry,"fan")
        if (!fan && entry.tempAvailable !== false && typeof entry.tempC === "number" && Number.isFinite(entry.tempC))
            return selected(result("TEMP",entry.tempC.toFixed(1)+"°C","live"),entry,"temperature")
        return selected(result(fan?"FAN":"TEMP"),entry,fan?"fan":"temperature")
    }
    if (mode===3) return system(entry,systemSubMode==="ALL"?"SYS":systemSubMode)
    // Existing CPU++ network badge applies to Favorites, ID and Settings.
    if (network && network.code === "online") return result("NET",network.label,"live")
    if (network && network.code === "limited") return result("NET",network.label,"stalled")
    if (network && network.code === "offline") return result("NET",network.label,"offline")
    return result("NET")
}
// Only real, contiguous successful measurements for one existing fixed metric.
// Never bridge gaps, nulls, failures, or invent waveform samples.
function percentTrace(rows, metric) {
    if (!Array.isArray(rows) || !["cpuPercent","memoryPercent","swapPercent","rootStoragePercent"].includes(metric)) return []
    const tail=[]
    for(let i=rows.length-1; i>=0 && tail.length<64; --i) {
        const row=rows[i]
        const value=row && row.values && row.values[metric]
        if (!row || row.outcome!=="success" || !knownNumber(value) || value>100) break
        tail.unshift(value)
        if (row.gapBefore) break
    }
    return tail.length<2 ? [] : tail.map((value,i)=>({
        x:25+i*110/(tail.length-1), y:57-value*27/100
    }))
}

// Linear calibrated display of consecutive observed samples only. Rates use
// total measured read+write or receive+transmit; not link speed or utilization.
function traceFrame(rows,metric,kind) {
    const empty={points:[],axis:metric||kind?"NO HISTORY":"STATUS ONLY",lower:0,upper:0};
    if (!Array.isArray(rows) || (!metric&&!kind)) return empty;
    const percent=!!metric||kind==="gpu";
    if (metric&&!["cpuPercent","memoryPercent","swapPercent","rootStoragePercent"].includes(metric)) return empty;
    if (!metric&&!["temperature","fan","gpu","disk","network"].includes(kind))return empty;
    const tail=[];
    for(let i=rows.length-1;i>=0&&tail.length<64;--i) {
        const row=rows[i],v=metric?row?.values?.[metric]:row?.value;
        if (!row||row.outcome!=="success"||typeof v!=="number"||!Number.isFinite(v)
                || (kind==="temperature"?v<-273.15||v>1000:v<0)
                || (percent&&v>100))break;
        tail.unshift({v:v,t:row.atMs});
        if(row.gapBefore)break;
    }
    if(tail.length<2)return empty;
    let min=tail[0].v,max=tail[0].v;
    for(const p of tail){min=Math.min(min,p.v);max=Math.max(max,p.v)}
    let lower=0,upper=100,unit="%",axis="";
    if(kind==="temperature"){
        lower=Math.min(0,Math.floor(min/25)*25);upper=Math.max(100,Math.ceil(max/25)*25);unit="°C";
    } else if(kind==="fan") {
        upper=Math.max(1000,Math.ceil(max/500)*500);unit=" RPM";
    } else if(kind==="disk"||kind==="network"){
        const units=["B/s","KiB/s","MiB/s","GiB/s","TiB/s"];
        let i=0,n=Math.max(max,1024);
        while(n>=1024&&i<units.length-1){n/=1024;i++}
        const magnitude=Math.pow(10,Math.floor(Math.log10(n)));
        const step=[1,2,5,10].find(x=>x*magnitude>=n);
        upper=step*magnitude*Math.pow(1024,i);
        unit=" "+units[i];
        axis=(kind==="disk"?"R+W ":"RX+TX ")+"0–"+step*magnitude+unit;
    }
    if(!axis)axis=lower+"–"+upper+unit;
    const first=tail[0].t,last=tail[tail.length-1].t;
    const timed=Number.isFinite(first)&&Number.isFinite(last)&&last>first
        && tail.every((p,i)=>Number.isFinite(p.t)&&(i===0||p.t>tail[i-1].t));
    if(timed)axis+=" // "+Math.round((last-first)/100)/10+"s";
    const points=tail.map((p,i)=>({x:25+(timed?(p.t-first)/(last-first):i/(tail.length-1))*110,
        y:57-(p.v-lower)*27/(upper-lower)}));
    return {points:points,axis:axis,lower:lower,upper:upper};
}
