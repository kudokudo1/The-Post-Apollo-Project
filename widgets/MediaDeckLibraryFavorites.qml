import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: store
    visible: false
    property bool active: false
    property string storageDirectory: Quickshell.dataDir
    property bool cardBacked: false
    onStorageDirectoryChanged: { ready=false; tracks=[]; pending=null; errorText="" }
    property bool ready: false
    property string errorText: ""
    property var tracks: []
    property var pending: null
    signal saved(bool removed)
    signal failure(string reason)

    function absolutePath(raw) {
        if (typeof raw !== "string" || raw.length < 2 || raw.length > 4096
                || raw[0] !== "/" || /[\x00-\x1f\x7f]/.test(raw)) return false;
        return raw.slice(1).split("/").every(part => part && part !== "." && part !== "..");
    }

    function entry(record) {
        if (!record || !absolutePath(record.folder) || !absolutePath(record.path)
                || !record.path.startsWith(record.folder + "/") || typeof record.title !== "string")
            return null;
        const title = record.title.replace(/[\x00-\x1f\x7f]/g, " ").trim().slice(0, 110);
        if (!title) return null;
        return {folder:record.folder, path:record.path, title,
                ref:{source:"local-mpd",kind:"track",id:record.path}};
    }

    function fromHighlight(item, folder) {
        if (!item || item.ref?.source !== "local-mpd" || item.ref?.kind !== "track"
                || typeof item.ref.id !== "string" || !absolutePath(folder)) return null;
        const path = item.ref.id[0] === "/" ? item.ref.id : folder + "/" + item.ref.id;
        return entry({folder, path, title: String(item.title || path.split("/").pop())});
    }

    function read(text) {
        try {
            if (text.length > 180000) throw Error("size");
            const data = JSON.parse(text);
            if (data.version !== 1 || !Array.isArray(data.tracks) || data.tracks.length > 100) throw Error("version");
            const seen = new Set(), next = [];
            for (const row of data.tracks) {
                const item = entry(row);
                if (!item || seen.has(item.path)) throw Error("entry");
                seen.add(item.path);
                next.push(item);
            }
            tracks = next;
            ready = true;
            errorText = "";
        } catch (_) { ready = false; errorText = "LIBRARY FAVORITES FILE UNREADABLE"; }
    }

    function toggle(item) {
        const validated = entry(item);
        if (!active || !storageDirectory || !ready || pending || !validated) return false;
        const removed = tracks.some(row => row.path === validated.path);
        if (!removed && tracks.length >= 100) {
            failure("LIBRARY FAVORITES FULL / REMOVE A SONG FIRST");
            return false;
        }
        const next = removed ? tracks.filter(row => row.path !== validated.path) : tracks.concat([validated]);
        const payload = JSON.stringify({version:1, tracks:next.map(row =>
            ({folder:row.folder, path:row.path, title:row.title}))}) + "\n";
        if (payload.length > 180000) { failure("LIBRARY FAVORITES FILE FULL"); return false; }
        pending = {next,removed};
        file.setText(payload);
        return true;
    }

    FileView {
        id: file
        path: store.active && store.storageDirectory ? store.storageDirectory + "/hi-fi-library-favorites.json" : ""
        preload: store.active && !!store.storageDirectory
        blockLoading: store.cardBacked; blockWrites: store.cardBacked
        watchChanges: false
        atomicWrites: true
        printErrors: false
        onLoaded: if (store.active && store.storageDirectory) store.read(text())
        onLoadFailed: error => {
            if (store.active && store.storageDirectory && error === FileViewError.FileNotFound) store.ready = true;
            else store.errorText = "LIBRARY FAVORITES FILE UNREADABLE";
        }
        onSaved: {
            const result = store.pending;
            if (!result) return;
            store.tracks = result.next;
            store.pending = null;
            store.saved(result.removed);
        }
        onSaveFailed: {
            store.pending = null;
            store.failure("COULD NOT SAVE LIBRARY FAVORITE");
        }
    }
}
