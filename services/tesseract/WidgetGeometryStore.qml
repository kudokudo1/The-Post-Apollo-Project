import QtQuick
import Quickshell
import Quickshell.Io
import "WidgetGeometryPolicy.js" as Policy

// Instantiate once in the shell, not once per widget or popup.
// The owner explicitly saves a snapshot; only an acknowledged write is saved.
Scope {
    id: store
    readonly property string storagePath: Quickshell.dataDir + "/widget-geometry-v1.json"
    property string storageState: "loading"
    property string errorCode: ""
    property var document: Policy.initialDocument()
    property var pendingDocument: null
    property var queuedDocument: null
    signal geometrySaved()

    function acceptLoaded(raw) {
        if (storageState !== "loading") return;
        const result = Policy.parse(raw);
        if (!result.ok) {
            storageState = result.reason === "UNSUPPORTED_VERSION" ? "unsupported" : "error";
            errorCode = result.reason;
            return;
        }
        document = result.document;
        storageState = Object.keys(document.records).length ? "ready" : "empty";
        errorCode = "";
    }
    function recordForOutput(widgetId, output) {
        if (storageState !== "ready" && storageState !== "empty" && storageState !== "saving")
            return null;
        return Policy.forOutput(document, widgetId, output);
    }
    function save(widgetId, snapshot) {
        if (storageState !== "ready" && storageState !== "empty" && storageState !== "saving")
            return false;
        const result = Policy.put(queuedDocument || pendingDocument || document, widgetId, snapshot);
        if (!result.ok) return false;
        queuedDocument = result.document;
        if (storageState !== "saving") flush();
        return true;
    }
    function flush() {
        if (!queuedDocument || (storageState !== "ready" && storageState !== "empty"))
            return false;
        pendingDocument = queuedDocument;
        queuedDocument = null;
        storageState = "saving";
        geometryFile.setText(JSON.stringify(pendingDocument, null, 2) + "\n");
        return true;
    }
    FileView {
        id: geometryFile
        path: store.storagePath
        watchChanges: false
        atomicWrites: true
        blockWrites: false
        printErrors: false
        onLoaded: store.acceptLoaded(geometryFile.text())
        onLoadFailed: function(error) {
            if (store.storageState !== "loading") return;
            if (error === FileViewError.FileNotFound) {
                store.storageState = "empty";
                store.errorCode = "";
            } else {
                store.storageState = "error";
                store.errorCode = "FILE_LOAD_FAILED";
            }
        }
        onSaved: {
            if (store.storageState !== "saving" || !store.pendingDocument) return;
            store.document = store.pendingDocument;
            store.pendingDocument = null;
            store.storageState = "ready";
            store.errorCode = "";
            if (store.queuedDocument) store.flush();
            else store.geometrySaved();
        }
        onSaveFailed: function(error) {
            store.pendingDocument = null;
            store.queuedDocument = null;
            store.storageState = "error";
            store.errorCode = "FILE_SAVE_FAILED";
        }
    }
}
