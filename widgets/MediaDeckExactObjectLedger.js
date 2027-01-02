.pragma library

// Small session-only physical receipt ledger. Compare by exact object identity,
// never a path/name or an equivalent copied receipt. Deliberately avoid Qt QV4
// weak hash tables: retired QML receipt keys may be collected between ejections.
// The bounded LRU holds only the most recently used objects (not durable data).
function create(capacity) {
    const entries = [];
    function index(key) {
        if (!key || typeof key !== "object") return -1;
        for (let i=entries.length-1; i>=0; --i)
            if (entries[i].key === key) return i;
        return -1;
    }
    return {
        has(key) { return index(key)>=0; },
        get(key) {
            const i=index(key);
            if(i<0) return undefined;
            const e=entries[i];
            if(i!==entries.length-1) { entries.splice(i,1);entries.push(e); }
            return e.value;
        },
        set(key,value) {
            if(!key || typeof key!=="object") return;
            const i=index(key);
            if(i>=0) entries.splice(i,1);
            entries.push({key,value});
            if(entries.length>capacity) entries.shift();
        },
        delete(key) {
            const i=index(key);
            if(i>=0) entries.splice(i,1);
            return i>=0;
        }
    };
}
