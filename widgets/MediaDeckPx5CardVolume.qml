import QtQuick
import Quickshell
import Quickshell.Io

// Durable identity and mounted root only. The original PX-5 owners retain
// their schemas and write authority. No filesystem operation is performed by
// the physical card or by insertion. An offline migration activates this.
Scope {
    id: volume
    property string baseDirectory: Quickshell.dataDir
    property bool mounted: false
    property string manifestState: "loading"
    property string journalState: "loading"
    property string volumeId: ""
    readonly property string mode: manifestState === "loading" || journalState === "loading" ? "loading"
        : journalState !== "absent" || manifestState === "invalid" ? "blocked"
        : manifestState === "valid" ? "card" : "legacy"
    readonly property string receiptId: mode === "card" ? "save-card:volume:" + volumeId : ""
    readonly property string storageFolder: mode === "legacy" ? baseDirectory
        : mode === "card" && mounted ? baseDirectory + "/save-card-volumes/" + volumeId : ""
    FileView {
        path: volume.baseDirectory + "/px5-card-volume-v1.json"
        preload: true; blockLoading: true; watchChanges: false; printErrors: false
        onLoaded: {
            try {
                const raw=text(); const data=raw.length<=2048 ? JSON.parse(raw) : null;
                if (!data || Object.keys(data).sort().join(",")!=="id,version" || data.version!==1
                        || typeof data.id!=="string" || !/^[0-9a-f]{32}$/.test(data.id)) throw Error("invalid volume");
                volume.volumeId=data.id;
                volume.manifestState="valid";
            } catch (_) { volume.manifestState="invalid"; }
        }
        onLoadFailed: error=>volume.manifestState=error===FileViewError.FileNotFound ? "absent" : "invalid"
    }
    FileView {
        path: volume.baseDirectory + "/px5-card-migration-v1.json"
        preload: true; blockLoading: true; watchChanges: false; printErrors: false
        onLoaded: volume.journalState="present"
        onLoadFailed: error=>volume.journalState=error===FileViewError.FileNotFound ? "absent" : "invalid"
    }
}
