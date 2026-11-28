// K8d: visual/draft-only resource editor. No actuation, defaults or host assumptions.
function cards() {
    return [
        {key:"cpu",title:"CPU",scope:"PRIORITY / LEADER THREAD; QUOTA / GROUP",controls:[
            {key:"quota",title:"QUOTA DRAFT",min:1,max:409600,step:1,unit:"% OF ONE CPU",initial:75},
            {key:"nice",title:"PRIORITY / NICE",min:-20,max:19,step:1,unit:"NICE",initial:0}
        ],note:"AFFINITY // CURRENT LEADER MASK ONLY; EXPANSION UNVERIFIED"},
        {key:"memory",title:"MEMORY",scope:"RLIMIT_AS / VIRTUAL ADDRESS SPACE",controls:[
            {key:"virtual",title:"ADDRESS SPACE",min:128,max:8192,step:128,unit:"MiB",initial:2048}
        ],note:"NOT AN RSS OR PHYSICAL RAM CAP"},
        {key:"swap",title:"SWAP",scope:"CGROUP / SHARED-GROUP BUDGET",controls:[
            {key:"budget",title:"SWAP BUDGET",min:0,max:8192,step:1,unit:"MiB",initial:1024}
        ],note:"CGROUP MEMBERSHIP AND DELEGATION UNVERIFIED; ZERO IS NOT SWAP PURGE"},
        {key:"disk",title:"DISK I/O",scope:"I/O PRIORITY / THREAD; BANDWIDTH / GROUP",controls:[
            {key:"read",title:"READ DRAFT",min:1,max:512,step:1,unit:"MiB/s",initial:64},
            {key:"write",title:"WRITE DRAFT",min:1,max:512,step:1,unit:"MiB/s",initial:64}
        ],note:"BLOCK DEVICE / CGROUP UNVERIFIED; NO CAP IS NOT RESTORE"},
        {key:"threads",title:"THREADS",scope:"CGROUP / TASK COUNT",controls:[
            {key:"tasks",title:"TASK COUNT",min:1,max:512,step:1,unit:"TASKS",initial:64}
        ],note:"SHARED CGROUP; LIMITS NEW TASKS, NOT EXISTING THREADS"},
        {key:"gpu",title:"GPU",scope:"READ-ONLY OBSERVATION",controls:[],
            note:"NO VERIFIED PER-PROCESS GPU / VRAM CONTROL"},
        {key:"network",title:"NETWORK",scope:"NAMESPACE OBSERVATION",controls:[],
            note:"NO VERIFIED PER-PROCESS BANDWIDTH CONTROL"}
    ];
}
function find(key) {
    var rows=cards();
    for(var i=0;i<rows.length;i++) if(rows[i].key===key) return rows[i];
    return null;
}
function identity(target) {
    if(!target||!Number.isSafeInteger(Number(target.pid))||Number(target.pid)<=1
            ||!Number.isSafeInteger(Number(target.startTicks))||Number(target.startTicks)<=0
            ||typeof target.comm!=="string"||!target.comm) return "";
    return JSON.stringify([Number(target.pid),Number(target.startTicks),target.comm]);
}
function priorityPresets() {
    return [{key:"normal",label:"NORMAL",nice:0},
        {key:"background",label:"BACKGROUND",nice:10},
        {key:"lowest",label:"LOWEST",nice:19}];
}
function hasValue(previous,key,field) {
    var entry=previous[key];
    return !!entry && !!entry.values && Object.prototype.hasOwnProperty.call(entry.values,field);
}
function stagePriorityPreset(previous,key) {
    var presets=priorityPresets();
    for(var i=0;i<presets.length;i++)
        if(presets[i].key===key) return stageValue(previous,"cpu","nice",presets[i].nice);
    return previous;
}
function stageMode(previous,key,mode) {
    var spec=find(key);
    if(!spec||!spec.controls.length||["off","manual","auto","hold"].indexOf(mode)<0)
        return previous;
    var result=Object.assign({},previous);
    var existing=result[key]||{mode:"hold",values:{}};
    result[key]={mode:mode,values:Object.assign({},existing.values)};
    return result;
}
function stageValue(previous,key,field,value) {
    if(key==="swap"&&field==="budget") return stageSwap(previous,"budget",value);
    if(key==="threads"&&field==="tasks") return stageTasks(previous,"budget",value);
    if(key==="cpu"&&field==="quota") return stageQuota(previous,"budget",value,100);
    if(key==="disk"&&(field==="read"||field==="write")) {
        if(typeof value!=="number"||!isFinite(value)) return previous;
        return stageBandwidth(previous,field,"budget",Math.max(1,Math.min(512,Math.round(value))));
    }
    var spec=find(key);
    if(!spec) return previous;
    var control=null;
    for(var i=0;i<spec.controls.length;i++)
        if(spec.controls[i].key===field) control=spec.controls[i];
    if(!control||typeof value!=="number"||!isFinite(value)) return previous;
    var normalized=Math.max(control.min,Math.min(control.max,value));
    normalized=control.min+Math.round((normalized-control.min)/control.step)*control.step;
    normalized=Math.max(control.min,Math.min(control.max,normalized));
    var result=Object.assign({},previous);
    var existing=result[key]||{mode:"hold",values:{}};
    var values=Object.assign({},existing.values);
    values[field]=normalized;
    result[key]={mode:"manual",values:values};
    return result;
}
function mode(previous,key) {
    return previous[key]?previous[key].mode:(key==="cpu"||key==="disk"||key==="swap"||key==="threads"?"manual":"hold");
}
function value(previous,key,field) {
    var spec=find(key);
    if(!spec) return null;
    for(var i=0;i<spec.controls.length;i++) if(spec.controls[i].key===field) {
        var selected=previous[key]&&previous[key].values;
        return selected&&Object.prototype.hasOwnProperty.call(selected,field)
            ?selected[field]:spec.controls[i].initial;
    }
    return null;
}
// Parse Linux Cpus_allowed_list, never derive CPU IDs from a count.
function cpuIds(mask) {
    if(typeof mask!=="string"||!mask||mask.length>4096) return [];
    var result=[];
    var parts=mask.split(",");
    for(var i=0;i<parts.length;i++) {
        if(!/^\d+(?:-\d+)?$/.test(parts[i])) return [];
        var bounds=parts[i].split("-"),lo=Number(bounds[0]),hi=Number(bounds[bounds.length-1]);
        if(!Number.isSafeInteger(lo)||!Number.isSafeInteger(hi)||lo<0||hi<lo||hi>1048575||hi-lo>4095) return [];
        for(var cpu=lo;cpu<=hi;cpu++) {
            if(result.length>=4096||result.indexOf(cpu)>=0) return [];
            result.push(cpu);
        }
    }
    return result.sort((a,b)=>a-b);
}
function stageAffinity(previous,allowed,selected) {
    if(!Array.isArray(allowed)||!Array.isArray(selected)||!selected.length
        ||selected.some(x=>!Number.isSafeInteger(x)||allowed.indexOf(x)<0)
        ||new Set(selected).size!==selected.length) return previous;
    var result=Object.assign({},previous);
    var entry=previous.cpu||{mode:"manual",values:{}};
    result.cpu={mode:"manual",values:Object.assign({},entry.values,{affinity:selected.slice().sort((a,b)=>a-b)})};
    return result;
}
function affinitySelection(previous,allowed) {
    var entry=previous.cpu,selected=entry&&entry.values&&entry.values.affinity;
    return Array.isArray(selected)&&selected.length&&selected.every(x=>allowed.indexOf(x)>=0)
        ?selected.slice():allowed.slice();
}
function dropAffinity(previous) {
    if(!hasValue(previous,"cpu","affinity")) return previous;
    var result=Object.assign({},previous),entry=previous.cpu;
    var values=Object.assign({},entry.values);
    delete values.affinity;
    if(!Object.keys(values).length&&entry.mode==="manual") delete result.cpu;
    else result.cpu={mode:entry.mode,values:values};
    return result;
}
function ioPriority(previous) {
    var entry=previous.disk, p=entry&&entry.values&&entry.values.ioPriority;
    return p || {kind:"best_effort",level:4};
}
function stageIoPriority(previous,kind,level) {
    if(kind!=="best_effort"&&kind!=="idle") return previous;
    if(kind==="best_effort"&&(!Number.isInteger(level)||level<0||level>7)) return previous;
    var result=Object.assign({},previous);
    var entry=previous.disk||{mode:"manual",values:{}};
    var priority=kind==="idle"?{kind:kind}:{kind:kind,level:level};
    result.disk={mode:"manual",values:Object.assign({},entry.values,{ioPriority:priority})};
    return result;
}
// A finite zero and the kernel's "max" token are different requests.
function swapChoice(previous) {
    var entry=previous.swap, values=entry&&entry.values;
    if(values&&values.swapKind==="uncapped") return {kind:"uncapped"};
    if(values&&values.swapKind==="budget") return {kind:"budget",mib:values.budget};
    return {kind:"preview",mib:1024};
}
function stageSwap(previous,kind,mib) {
    if(kind!=="budget"&&kind!=="uncapped") return previous;
    if(kind==="budget"&&(!Number.isSafeInteger(mib)||mib<0||mib>8192)) return previous;
    var result=Object.assign({},previous);
    var values=kind==="budget"?{swapKind:kind,budget:mib}:{swapKind:kind};
    result.swap={mode:"manual",values:values};
    return result;
}
// Range is a planning reference derived from the observed leader mask,
 // never a claim about cgroup capacity or write permission.
function quotaChoice(previous) {
    var entry=previous.cpu, values=entry&&entry.values;
    if(values&&values.quotaKind==="uncapped") return {kind:"uncapped"};
    if(values&&Number.isSafeInteger(values.quota)) return {kind:"budget",percent:values.quota};
    return {kind:"preview",percent:75};
}
function quotaRange(previous,allowed) {
    var count=Array.isArray(allowed)?Math.min(4096,allowed.length):0;
    var choice=quotaChoice(previous);
    return Math.max(100,count*100,choice.kind==="budget"?choice.percent:0);
}
function stageQuota(previous,kind,percent,maximum) {
    if(kind!=="budget"&&kind!=="uncapped") return previous;
    if(kind==="budget"&&(!Number.isSafeInteger(maximum)||maximum<100||maximum>409600
        ||!Number.isSafeInteger(percent)||percent<1||percent>maximum)) return previous;
    var result=Object.assign({},previous);
    var entry=previous.cpu||{mode:"manual",values:{}};
    var values=Object.assign({},entry.values,{quotaKind:kind});
    if(kind==="budget") values.quota=percent;
    else delete values.quota;
    result.cpu={mode:"manual",values:values};
    return result;
}
// Each direction has its own finite value or explicit max token.
// No device is chosen until block-device and group scope are qualified.
function bandwidthChoice(previous,direction) {
    if(direction!=="read"&&direction!=="write") return null;
    var entry=previous.disk, values=entry&&entry.values;
    if(values&&values[direction+"Kind"]==="uncapped") return {kind:"uncapped"};
    if(values&&Number.isSafeInteger(values[direction])) return {kind:"budget",mib:values[direction]};
    return {kind:"preview",mib:64};
}
function stageBandwidth(previous,direction,kind,mib) {
    if(direction!=="read"&&direction!=="write") return previous;
    if(kind!=="budget"&&kind!=="uncapped") return previous;
    if(kind==="budget"&&(!Number.isSafeInteger(mib)||mib<1||mib>512)) return previous;
    var result=Object.assign({},previous);
    var entry=previous.disk||{mode:"manual",values:{}};
    var values=Object.assign({},entry.values);
    values[direction+"Kind"]=kind;
    if(kind==="budget") values[direction]=mib;
    else delete values[direction];
    result.disk={mode:"manual",values:values};
    return result;
}
function taskChoice(previous) {
    var entry=previous.threads, values=entry&&entry.values;
    if(values&&values.taskKind==="uncapped") return {kind:"uncapped"};
    if(values&&values.taskKind==="budget") return {kind:"budget",count:values.tasks};
    return {kind:"preview",count:64};
}
function stageTasks(previous,kind,count) {
    if(kind!=="budget"&&kind!=="uncapped") return previous;
    if(kind==="budget"&&(!Number.isSafeInteger(count)||count<1||count>512)) return previous;
    var result=Object.assign({},previous);
    result.threads={mode:"manual",values:kind==="budget"?{taskKind:kind,tasks:count}:{taskKind:kind}};
    return result;
}
function stepTasks(previous,delta) {
    if(delta!==1&&delta!==-1) return previous;
    var choice=taskChoice(previous);
    var count=choice.kind==="uncapped"?64:choice.count;
    var next=count+delta;
    if(next<1||next>512) return previous;
    return stageTasks(previous,"budget",next);
}
function summary(previous) {
    var lines=[];
    var rows=cards();
    for(var i=0;i<rows.length;i++) {
        var spec=rows[i],entry=previous[spec.key];
        if(!entry) continue;
        var description=spec.title+" // "+entry.mode.toUpperCase();
        if(entry.mode==="manual") {
            var fields=[];
            for(var j=0;j<spec.controls.length;j++) {
                var c=spec.controls[j];
                // Priority and quota are different kernel operations. Never
                // turn a placeholder value into a requested CPU setting.
                if(spec.key==="swap"||spec.key==="threads"||((spec.key==="cpu"||spec.key==="disk")&&!hasValue(previous,spec.key,c.key))) continue;
                fields.push(c.title+" "+value(previous,spec.key,c.key)+" "+c.unit);
            }
            if(spec.key==="cpu"&&quotaChoice(previous).kind==="uncapped") fields.push("CPU QUOTA NO CAP // cpu.max=max");
            if(spec.key==="cpu"&&hasValue(previous,"cpu","affinity")) fields.push("AFFINITY "+entry.values.affinity.join(","));
            if(spec.key==="disk") {
                if(bandwidthChoice(previous,"read").kind==="uncapped") fields.push("READ NO CAP // rbps=max");
                if(bandwidthChoice(previous,"write").kind==="uncapped") fields.push("WRITE NO CAP // wbps=max");
            }
            if(spec.key==="disk"&&hasValue(previous,"disk","ioPriority")) {
                var p=entry.values.ioPriority;
                fields.push(p.kind==="idle"?"I/O PRIORITY IDLE":"I/O PRIORITY BEST EFFORT "+p.level);
            }
            if(spec.key==="swap") {
                var swap=swapChoice(previous);
                if(swap.kind==="uncapped") fields.push("NO CAP // memory.swap.max=max");
                else if(swap.kind==="budget") fields.push("SWAP BUDGET "+swap.mib+" MiB");
            }
            if(spec.key==="threads") {
                var tasks=taskChoice(previous);
                if(tasks.kind==="uncapped") fields.push("NO CAP // pids.max=max");
                else if(tasks.kind==="budget") fields.push("TASK COUNT "+tasks.count+" TASKS");
            }
            description+=" // "+(fields.length?fields.join(" · "):"NO "+spec.key.toUpperCase()+" VALUES SELECTED");
        }
        if(entry.mode==="auto") description+=" // POLICY NOT DEFINED";
        lines.push(description);
    }
    return lines;
}

// UI intent only; the shared gateway independently revalidates every request.
function priorityIntent(staged,memoryPercent,record) {
    if (memoryPercent!==-1 || !record || !record.current
            || (record.state!=="observed" && record.state!=="managed")) return null;
    const keys=Object.keys(staged);
    let target, operation;
    if (!keys.length && record.state==="managed") {
        target=record.original; operation="restore";
    } else {
        if (keys.length!==1 || keys[0]!=="cpu" || staged.cpu.mode!=="manual"
                || !staged.cpu.values || Object.keys(staged.cpu.values).length!==1
                || !hasValue(staged,"cpu","nice")) return null;
        target=staged.cpu.values.nice;
        operation=record.state==="managed" && target===record.original ? "restore" : "apply";
    }
    const s=record.current;
    if (![target,record.original,s.nice].every(n=>Number.isInteger(n)&&n>=-20&&n<=19)
            || !Number.isInteger(s.soft)||s.soft<1||s.soft>40
            || Math.min(target,record.original,s.nice)<20-s.soft || target===s.nice) return null;
    return {operation:operation,target:target};
}

// A managed original remains available after the effective mask narrows.
function validAffinityMask(ids) {
    return Array.isArray(ids)&&ids.length>0&&ids.length<=256
        && ids.every((n,i)=>Number.isSafeInteger(n)&&n>=0&&n<=1048575&&(i===0||n>ids[i-1]));
}
function sameAffinityMask(a,b) {
    return validAffinityMask(a)&&validAffinityMask(b)&&a.length===b.length&&a.every((n,i)=>n===b[i]);
}
function affinityCustody(record) {
    return !!record&&(record.state==="observed"||record.state==="managed")
        && validAffinityMask(record.original)&&record.current&&validAffinityMask(record.current.cpus)
        && record.current.cpus.every(n=>record.original.includes(n));
}
function affinityIntent(staged,memoryPercent,record) {
    if (memoryPercent!==-1||!affinityCustody(record)) return null;
    const keys=Object.keys(staged);
    let target;
    if (!keys.length&&record.state==="managed") target=record.original;
    else {
        if (keys.length!==1||keys[0]!=="cpu"||staged.cpu.mode!=="manual"
            ||!staged.cpu.values||Object.keys(staged.cpu.values).length!==1
            ||!hasValue(staged,"cpu","affinity")) return null;
        target=staged.cpu.values.affinity;
    }
    if (!validAffinityMask(target)||!target.every(n=>record.original.includes(n))
        ||sameAffinityMask(target,record.current.cpus)) return null;
    return {operation:record.state==="managed"&&sameAffinityMask(target,record.original)?"restore":"apply",
        target:target.slice()};
}

// Raw kernel NONE/default must not be silently converted to BEST EFFORT 4.
function validIoRaw(n) {
    return Number.isInteger(n)&&(n===0||(n>=16384&&n<=16391)||n===24576);
}
function ioCustody(record) {
    return !!record&&(record.state==="observed"||record.state==="managed")
        &&validIoRaw(record.original)&&record.current&&validIoRaw(record.current.raw);
}
function ioRawLabel(n) {
    return n===0?"DEFAULT (NONE)":n===24576?"IDLE"
        :validIoRaw(n)?"BEST EFFORT "+String(n-16384):"UNAVAILABLE";
}
function ioDisplay(staged,record) {
    if (hasValue(staged,"disk","ioPriority")||!ioCustody(record)) return ioPriority(staged);
    const n=record.current.raw;
    return n===0?{kind:"default"}:n===24576?{kind:"idle"}:{kind:"best_effort",level:n-16384};
}
function ioIntent(staged,memoryPercent,record) {
    if (memoryPercent!==-1||!ioCustody(record)) return null;
    const keys=Object.keys(staged);
    let target;
    if (!keys.length&&record.state==="managed") target=record.original;
    else {
        if (keys.length!==1||keys[0]!=="disk"||staged.disk.mode!=="manual"
            ||!staged.disk.values||Object.keys(staged.disk.values).length!==1
            ||!hasValue(staged,"disk","ioPriority")) return null;
        const p=staged.disk.values.ioPriority;
        if (!p) return null;
        if (p.kind==="idle") target=24576;
        else if (p.kind==="best_effort"&&Number.isInteger(p.level)&&p.level>=0&&p.level<=7)
            target=16384+p.level;
        else return null;
    }
    if (!validIoRaw(target)||target===record.current.raw) return null;
    const restore=record.state==="managed"&&target===record.original;
    if (target===0&&!restore) return null;
    return {operation:restore?"restore":"apply",target:target};
}


// One group operation per review. No implicit device, direction or mixed intent.
function groupIntent(staged,memoryPercent,selected,period,device) {
    if (memoryPercent!==-1 || Object.keys(staged).length!==1 || !staged[selected]
        || staged[selected].mode!=="manual" || !staged[selected].values) return null;
    const v=staged[selected].values;
    const keys=Object.keys(v);
    const exact=(...names)=>keys.length===names.length&&names.every(k=>keys.includes(k));
    const integer=(n,min,max)=>Number.isSafeInteger(n)&&n>=min&&n<=max;
    const plan=(kind,amount,direction=null,dev=null)=>({kind,change:"apply",amount,direction,device:dev});
    if (selected==="cpu"&&integer(period,1000,1000000)) {
        if (exact("quotaKind")&&v.quotaKind==="uncapped") return plan("cpu","max");
        if (exact("quotaKind","quota")&&v.quotaKind==="budget"&&integer(v.quota,1,25600)) {
            const amount=period*v.quota/100;
            if (integer(amount,1000,period*256)) return plan("cpu",amount);
        }
    }
    if (selected==="swap") {
        if (exact("swapKind")&&v.swapKind==="uncapped") return plan("swap","max");
        if (exact("swapKind","budget")&&v.swapKind==="budget"&&integer(v.budget,0,8192)) return plan("swap",v.budget);
    }
    if (selected==="threads") {
        if (exact("taskKind")&&v.taskKind==="uncapped") return plan("tasks","max");
        if (exact("taskKind","tasks")&&v.taskKind==="budget"&&integer(v.tasks,1,512)) return plan("tasks",v.tasks);
    }
    if (selected==="disk"&&typeof device==="string"&&/^[1-9][0-9]{0,6}:(0|[1-9][0-9]{0,6})$/.test(device)
        &&device.split(":").every(n=>Number(n)<1048576)) {
        for (const direction of ["read","write"]) {
            const k=direction+"Kind";
            if (exact(k)&&v[k]==="uncapped") return plan("io","max",direction,device);
            if (exact(k,direction)&&v[k]==="budget"&&integer(v[direction],1,512))
                return plan("io",v[direction],direction,device);
        }
    }
    return null;
}
