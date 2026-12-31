.pragma library

// Destructive app navigation needs stronger proof than the fuzzy app-name
// matching used for read-only display. Resolve canonical desktop ID or the
// desktop file's declared X11 StartupWMClass, not title/command substrings.
function exactIdentity(value) {
    return String(value||"").trim().replace(/\.desktop$/i,"").toLowerCase();
}
function exactWindow(entry,win) {
    if(!entry||!entry.id||entry._hiddenCommand||!win)return false;
    const id=exactIdentity(entry.id), startup=exactIdentity(entry.startupClass);
    const app=exactIdentity(win.appId), klass=exactIdentity(win.className);
    // A non-empty Wayland app_id has priority: never fall through to a
    // conflicting X11 class. Xwayland uses its actual WM_CLASS.
    if(app)return app===id;
    return !!klass&&(klass===id||!!startup&&klass===startup);
}
function resolve(entry,windows,rows,settled) {
    if(!settled||!entry||!Array.isArray(windows)||!Array.isArray(rows))return null;
    const byPid=new Map(),duplicate=new Set();
    for(const row of rows){
        if(!row||row._taskRecord!==true||!Number.isSafeInteger(row.pid)||row.pid<=1
            ||!Number.isSafeInteger(row.startTicks)||row.startTicks<=0||!String(row.comm||""))continue;
        if(byPid.has(row.pid))duplicate.add(row.pid);
        byPid.set(row.pid,row);
    }
    const pids=[];
    for(const win of windows){
        if(!exactWindow(entry,win))continue;
        const pid=Number(win.pid||0);
        if(!Number.isSafeInteger(pid)||!byPid.has(pid)||duplicate.has(pid))return null;
        if(!pids.includes(pid))pids.push(pid);
    }
    if(!pids.length)return null;
    function descends(pid,root){
        const seen=new Set();
        while(pid!==root){
            if(seen.has(pid)||duplicate.has(pid))return false;
            seen.add(pid);
            const row=byPid.get(pid), parent=row?byPid.get(Number(row.ppid||0)):null;
            if(!row||!parent||parent.startTicks>row.startTicks)return false;
            pid=parent.pid;
        }
        return true;
    }
    const roots=pids.filter(candidate=>pids.every(pid=>descends(pid,candidate)));
    // Independent app instances are not one restart target. A user can
    // select a particular process in KILL instead of relaunching each PID.
    return roots.length===1?byPid.get(roots[0]):null;
}
