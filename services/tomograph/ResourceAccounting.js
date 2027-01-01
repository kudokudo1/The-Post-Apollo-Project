// Strict adapter for the owner's demand-only structural accounting contract.
function normalize(result) {
    if (!result || result.ownerId!=="kill-store" || result.resourceId!=="mini-history-bank")
        return {status:"unavailable",usage:null};
    if (result.status==="legacy-unaccounted" || result.status==="not-initialized")
        return {status:result.status,usage:null};
    const u=result.usage;
    if(result.status!=="observed" || !u || u.ownerId!==result.ownerId || u.resourceId!==result.resourceId)
        return {status:"unavailable",usage:null};
    const out={};
    for(const key of ["processRecords","discontinuousRecords","favoriteRecords","numericBuffers","observationBuffers","allocatedSlots","occupiedSlots","retainedObservationObjects"]){
        if(!Number.isSafeInteger(u[key]) || u[key]<0)return {status:"unavailable",usage:null};
        out[key]=u[key];
    }
    if(out.occupiedSlots>out.allocatedSlots || out.retainedObservationObjects>out.allocatedSlots || out.discontinuousRecords>out.processRecords)
        return {status:"unavailable",usage:null};
    out.heapBytes=null;
    return {status:"observed",usage:out};
}
function read(reader) {
    if(typeof reader!=="function")return {status:"unavailable",usage:null};
    try{return normalize(reader());}catch(error){return {status:"unavailable",usage:null};}
}

 // Allowlisted structural counts only; no process identities or stream contents.
function normalizeTelemetry(result) {
    const unavailable={status:"unavailable",usage:null};
    if(!result || result.ownerId!=="kill-store" || result.resourceId!=="process-telemetry" || result.status!=="observed" || !result.usage)return unavailable;
    const out={};
    const count=v=>v===null || (Number.isSafeInteger(v)&&v>=0);
    for(const id of ["primary","cpuDetail"]) {
        const u=result.usage[id];
        if(!u)return unavailable;
        const row={};
        for(const k of ["rowCount","snapshotCpuEntries","snapshotIoEntries","miniCpuEntries","miniIoEntries","detailRequestFields"]) {
            if(!count(u[k]))return unavailable;
            row[k]=u[k];
        }
        if(typeof u.detailBaselinePresent!=="boolean")return unavailable;
        row.detailBaselinePresent=u.detailBaselinePresent;
        row.accountingLifetime=typeof u.accountingLifetime==="string" && u.accountingLifetime.length>0 && u.accountingLifetime.length<=128 ? u.accountingLifetime : null;
        row.acquisitionCounts=null;
        if(u.acquisitionCounts!==undefined && u.acquisitionCounts!==null) {
            const counts={};
            for(const kind of ["snapshot","mini","detail"]) {
                const c=u.acquisitionCounts[kind], clean={};
                if(!c)return unavailable;
                for(const key of ["attempts","settled","successful","failed","expired"]) {
                    if(!Number.isSafeInteger(c[key]) || c[key]<0)return unavailable;
                    clean[key]=c[key];
                }
                if(clean.settled>clean.attempts || clean.successful+clean.failed+clean.expired!==clean.settled)return unavailable;
                clean.timing=null;
                if(c.timing!==undefined && c.timing!==null) {
                    const t=c.timing, timing={};
                    for(const key of ["intervalMs","durationMs","durationMaxMs"]) {
                        if(!count(t[key]))return unavailable;
                        timing[key]=t[key];
                    }
                    for(const key of ["durationCount","durationTotalMs","clockRejects"]) {
                        if(!Number.isSafeInteger(t[key]) || t[key]<0)return unavailable;
                        timing[key]=t[key];
                    }
                    if(timing.intervalMs===0 || timing.durationCount>clean.settled || (timing.durationCount===0 && (timing.durationTotalMs!==0 || timing.durationMaxMs!==null))
                        || (timing.durationCount>0 && (timing.durationMaxMs===null || timing.durationMaxMs>timing.durationTotalMs))
                        || (timing.durationMs!==null && (timing.durationMaxMs===null || timing.durationMs>timing.durationMaxMs)))return unavailable;
                    clean.timing=timing;
                }
                clean.completionTiming=null;
                if(c.completionTiming!==undefined && c.completionTiming!==null) {
                    const t=c.completionTiming, timing={};
                    for(const key of ["lastMs","maxMs"]) {
                        if(!count(t[key]))return unavailable;
                        timing[key]=t[key];
                    }
                    for(const key of ["count","totalMs","clockRejects"]) {
                        if(!Number.isSafeInteger(t[key]) || t[key]<0)return unavailable;
                        timing[key]=t[key];
                    }
                    if(timing.count+timing.clockRejects>clean.settled
                        || (timing.count===0 && (timing.totalMs!==0 || timing.maxMs!==null))
                        || (timing.count>0 && (timing.maxMs===null || timing.maxMs>timing.totalMs))
                        || (timing.lastMs!==null && (timing.maxMs===null || timing.lastMs>timing.maxMs)))return unavailable;
                    clean.completionTiming=timing;
                }
                counts[kind]=clean;
            }
            row.acquisitionCounts=counts;
        }
        row.executionEvidence=null;
        if(u.executionEvidence!==undefined && u.executionEvidence!==null) {
            const e=u.executionEvidence;
            if(!Number.isSafeInteger(e.historyTicketsIssued) || e.historyTicketsIssued<0
                    || typeof e.completionProbeEnabled!=="boolean")return unavailable;
            if(e.completionProbeEnabled ? (!Number.isSafeInteger(e.completionCallbacksObserved) || e.completionCallbacksObserved<0) : e.completionCallbacksObserved!==null)return unavailable;
            row.executionEvidence={historyTicketsIssued:e.historyTicketsIssued,
                completionProbeEnabled:e.completionProbeEnabled,
                completionCallbacksObserved:e.completionCallbacksObserved};
        }
        for(const k of ["snapshot","mini","detail"]) {
            const t=u[k];
            if(!t || typeof t.present!=="boolean" || !count(t.stdoutUnits) || !count(t.stderrUnits))return unavailable;
            row[k]={present:t.present,stdoutUnits:t.stdoutUnits,stderrUnits:t.stderrUnits,lifecycle:null};
            // Older structural reports remain usable; missing lifecycle is unknown.
            if(t.lifecycle!==undefined && t.lifecycle!==null) {
                const l=t.lifecycle, clean={};
                for(const key of ["running","loading"]) {
                    if(typeof l[key]!=="boolean")return unavailable;
                    clean[key]=l[key];
                }
                for(const key of ["stdoutDone","stderrDone","exited","expired"]) {
                    if(t.present ? typeof l[key]!=="boolean" : l[key]!==null)return unavailable;
                    clean[key]=l[key];
                }
                row[k].lifecycle=clean;
            }
        }
        out[id]=row;
    }
    return {status:"observed",usage:out};
}
function readTelemetry(reader) {
    try{return typeof reader==="function"?normalizeTelemetry(reader()):{status:"unavailable",usage:null};}
    catch(error){return {status:"unavailable",usage:null};}
}

function normalizeDetailHistory(result) {
    const unavailable={status:"unavailable",usage:null};
    if(!result || result.ownerId!=="kill-store" || result.resourceId!=="selected-detail-histories" || result.status!=="observed" || !result.usage)return unavailable;
    const out={};
    for(const id of ["appControl","cpuPlus"]) {
        const u=result.usage[id];
        if(!u || typeof u.selectionRetained!=="boolean")return unavailable;
        const row={};
        for(const key of ["arrays","samples","limitPerSeries","overLimitSeries"]) {
            if(!Number.isSafeInteger(u[key]) || u[key]<0)return unavailable;
            row[key]=u[key];
        }
        if(row.overLimitSeries>row.arrays || row.limitPerSeries===0)return unavailable;
        row.selectionRetained=u.selectionRetained;
        row.allocatedSlots=null;
        row.heapBytes=null;
        out[id]=row;
    }
    return {status:"observed",usage:out};
}
function readDetailHistory(reader) {
    try{return typeof reader==="function"?normalizeDetailHistory(reader()):{status:"unavailable",usage:null};}
    catch(error){return {status:"unavailable",usage:null};}
}

 // Six fixed paths from a single normalized manual snapshot. No owner calls.
function executionOverview(snapshot, order) {
    if(!snapshot || snapshot.status!=="observed" || !snapshot.usage)return [];
    const rows=[];
    for(const id of ["primary","cpuDetail"]) {
        const u=snapshot.usage[id];
        for(const kind of ["snapshot","mini","detail"]) {
            const c=u && u.acquisitionCounts ? u.acquisitionCounts[kind] : null;
            const h=c ? c.completionTiming : null;
            const t=c ? c.timing : null;
            rows.push({id:id+"/"+kind,label:(id==="primary"?"PRIMARY":"APOLLO CONSOLE DETAIL")+" / "+(kind==="snapshot"?"CENSUS":kind.toUpperCase()),
                attempts:c ? c.attempts : null,
                settled:c ? c.settled : null,
                handlerMs:h && h.count>0 ? h.totalMs : null,
                handlerSamples:h ? h.count : null,
                handlerRejected:h ? h.clockRejects : null,
                handlerMaxMs:h ? h.maxMs : null,
                settlementMaxMs:t ? t.durationMaxMs : null});
        }
    }
    const key=order==="attempts"?"attempts":order==="max"?"handlerMaxMs":"handlerMs";
    return rows.sort((a,b)=>{
        if(a[key]===null && b[key]!==null)return 1;
        if(b[key]===null && a[key]!==null)return -1;
        return a[key]===b[key] ? 0 : b[key]-a[key];
    });
}

 // Compare only normalized reports from the same ephemeral owner lifetime.
function executionInterval(baseline, current) {
    const invalid=status=>({status:status,elapsedMs:null,rows:[]});
    if(!baseline || !current || !baseline.snapshot || !current.snapshot ||
        baseline.snapshot.status!=="observed" || current.snapshot.status!=="observed")return invalid("no-pair");
    const elapsed=current.atMs-baseline.atMs;
    if(!Number.isSafeInteger(baseline.atMs)||!Number.isSafeInteger(current.atMs)||!Number.isSafeInteger(elapsed)||elapsed<=0)return invalid("invalid-clock");
    const rows=[];
    const delta=(a,b,key)=>Number.isSafeInteger(a[key]) && Number.isSafeInteger(b[key]) && b[key]>=a[key] ? b[key]-a[key] : null;
    for(const id of ["primary","cpuDetail"]) {
        const a=baseline.snapshot.usage[id], b=current.snapshot.usage[id];
        const same=!!(a&&b&&a.accountingLifetime&&a.accountingLifetime===b.accountingLifetime);
        for(const kind of ["snapshot","mini","detail"]) {
            const x=a&&a.acquisitionCounts?a.acquisitionCounts[kind]:null;
            const y=b&&b.acquisitionCounts?b.acquisitionCounts[kind]:null;
            const row={id:id+"/"+kind,label:(id==="primary"?"PRIMARY":"APOLLO CONSOLE DETAIL")+" / "+(kind==="snapshot"?"CENSUS":kind.toUpperCase()),status:"unavailable",attempts:null,settled:null,attemptRate:null,handlerMs:null,handlerSamples:null,handlerRejected:null};
            rows.push(row);
            if(!same) {row.status="lifetime-unknown-or-changed";continue;}
            if(!x||!y)continue;
            const keys=["attempts","settled","successful","failed","expired"];
            if(keys.some(k=>delta(x,y,k)===null)){row.status="counter-reset";continue;}
            row.status="observed";
            row.attempts=delta(x,y,"attempts");
            row.settled=delta(x,y,"settled");
            row.attemptRate=row.attempts*1000/elapsed;
            const h=x.completionTiming,j=y.completionTiming;
            if(!h||!j)continue;
            const samples=delta(h,j,"count"), rejected=delta(h,j,"clockRejects"), total=delta(h,j,"totalMs");
            if(samples===null||rejected===null||total===null)continue;
            row.handlerSamples=samples;
            row.handlerRejected=rejected;
            // Zero samples is no measured duration, not evidence of zero work.
            row.handlerMs=samples>0?total:null;
        }
    }
    return {status:"observed",elapsedMs:elapsed,rows:rows};
}

 // Reading inspection is independent of delta validity. Never subtract across owner lifetimes.
function comparisonReadings(reference, latest) {
    const reading=(wrapper,id,kind)=>{
        const u=wrapper&&wrapper.snapshot&&wrapper.snapshot.status==="observed"&&wrapper.snapshot.usage;
        return u&&u[id]&&u[id].acquisitionCounts ? u[id].acquisitionCounts[kind] : null;
    };
    const interval=executionInterval(reference,latest);
    const rows=[];
    for(const id of ["primary","cpuDetail"])for(const kind of ["snapshot","mini","detail"]){
        const a=reading(reference,id,kind),b=reading(latest,id,kind);
        const d=interval.rows.find(row=>row.id===id+"/"+kind);
        const valid=d&&d.status==="observed";
        const value=(c,k)=>c&&Number.isSafeInteger(c[k])?c[k]:null;
        const time=c=>c&&c.completionTiming&&c.completionTiming.count>0?c.completionTiming.totalMs:null;
        rows.push({label:(id==="primary"?"PRIMARY":"APOLLO CONSOLE DETAIL")+" / "+(kind==="snapshot"?"CENSUS":kind.toUpperCase()),
            status:d?d.status:interval.status,
            metrics:[
                {label:"Collection attempts",unit:"",reference:value(a,"attempts"),latest:value(b,"attempts"),difference:valid?d.attempts:null},
                {label:"Completed attempts",unit:"",reference:value(a,"settled"),latest:value(b,"settled"),difference:valid?d.settled:null},
                {label:"Measured handler duration",unit:"ms",reference:time(a),latest:time(b),difference:valid?d.handlerMs:null}
            ],rate:valid?d.attemptRate:null});
    }
    return rows;
}
