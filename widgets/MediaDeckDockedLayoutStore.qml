import QtQuick
import Quickshell
import Quickshell.Io

// Presentation only. This owner never stores playback, claims or native
// windows, and only an explicit Save requests an atomic write.
Scope {
    id: store
    property bool enabled: false
    property string storageDirectory: Quickshell.dataDir
    property bool cardBacked: false
    onStorageDirectoryChanged: { saved=null; pending=null; state="loading" }
    property string state: "loading"
    property var saved: null
    property var pending: null
    readonly property bool writable: !!storageDirectory && (state === "empty" || state === "ready")
    function exact(v,keys) {
        return v && typeof v === "object" && !Array.isArray(v)
            && Object.keys(v).sort().join(",") === keys;
    }
    function valid(v) {
        if (!exact(v,"caseHeight,height,locks,open,output,tick,top,version,width,x,y") || v.version !== 1
                || typeof v.output !== "string" || !/^[A-Za-z0-9_.:-]{1,128}$/.test(v.output)
                || ![v.width,v.height,v.top,v.x,v.y,v.tick,v.caseHeight].every(Number.isSafeInteger)
                || v.width < 360 || v.width > 32768 || v.height < 240 || v.height > 32768
                || v.tick < 0 || v.tick > 100 || v.x < 0 || v.x >= v.width
                || v.y < 0 || v.top < 0 || v.caseHeight < 240 || v.y + v.top + v.caseHeight > v.height
                || !exact(v.locks,"dimension,position") || typeof v.locks.dimension !== "boolean"
                || typeof v.locks.position !== "boolean"
                || !exact(v.open,"optical,px6,px7,receiver,tray")
                || !Object.values(v.open).every(entry => typeof entry === "boolean")) return false;
        return true;
    }
    function save(snapshot) {
        if (!enabled || !writable || !valid(snapshot)) return false;
        // Keep an immutable-by-copy pending document until FileView acknowledges.
        pending = JSON.parse(JSON.stringify(snapshot));
        state = "saving";
        file.setText(JSON.stringify(pending) + "\n");
        return true;
    }
    FileView {
        id: file
        path: store.enabled && store.storageDirectory ? store.storageDirectory + "/hi-fi-docked-layout-v1.json" : ""
        preload: true
        watchChanges: false
        atomicWrites: true
        blockLoading: store.cardBacked
        blockWrites: store.cardBacked
        printErrors: false
        onLoaded: {
            if (!store.enabled || !store.storageDirectory || store.state !== "loading") return;
            try {
                const raw = text();
                const data = raw.length <= 2048 ? JSON.parse(raw) : null;
                if (store.valid(data)) { store.saved = data; store.state = "ready"; }
                else store.state = "invalid";
            } catch (_) { store.state = "invalid"; }
        }
        onLoadFailed: error => {
            if (store.enabled && store.storageDirectory && store.state === "loading")
                store.state = error === FileViewError.FileNotFound ? "empty" : "error";
        }
        onSaved: {
            if (store.state !== "saving" || !store.pending) return;
            store.saved = store.pending;
            store.pending = null;
            store.state = "ready";
        }
        onSaveFailed: {
            store.pending = null;
            store.state = "error";
        }
    }
}
