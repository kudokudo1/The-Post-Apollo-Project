import QtQuick
import Quickshell
import Quickshell.Io
import "ShellDisplayPolicy.js" as DisplayPolicy

// Local Post Apollo preference, not an operating-system display setting.
Scope {
    id: root

    readonly property var outputs: Quickshell.screens
    readonly property string preferredOutputName: state.name
    readonly property bool ready: state.loaded && state.writable
    readonly property bool saving: state.pending !== null
    readonly property var effectiveOutput:
        state.loaded ? DisplayPolicy.resolve(outputs, state.name) : null
    readonly property string statusText: state.status !== "" ? state.status
        : saving ? "SAVING DISPLAY PREFERENCE"
        : !state.loaded ? "READING DISPLAY PREFERENCE"
        : !effectiveOutput ? (state.name !== "" ? "PREFERRED SCREEN IS OFFLINE"
                                               : "NO SCREEN AT THE DESKTOP ORIGIN")
        : state.name === "" ? "AUTOMATIC" : "PREFERRED SCREEN"

    function selectOutput(name) {
        if (!ready || saving || !DisplayPolicy.nameValid(name))
            return false;
        if (name !== "" && !outputs.some(output => output.name === name))
            return false;
        if (name === state.name)
            return true;
        state.pending = name;
        state.status = "";
        settingsFile.setText(JSON.stringify({version: 1, output: name}) + "\n");
        return true;
    }

    QtObject {
        id: state
        property bool loaded: false
        property bool writable: false
        property string name: ""
        property var pending: null
        property string status: ""
    }

    // Read one tiny local preference before first mapping. Writes happen
    // only in response to an explicit UI choice and commit on save receipt.
    Component.onCompleted: settingsFile.text()
    FileView {
        id: settingsFile
        path: Quickshell.dataDir + "/display-preference-v1.json"
        preload: true
        blockLoading: true
        blockWrites: false
        atomicWrites: true
        printErrors: false
        watchChanges: false
        onLoaded: {
            if (state.loaded)
                return;
            const name = DisplayPolicy.fromText(settingsFile.text());
            if (name === null) {
                state.status = "INVALID PREFERENCE // CHOOSE A SCREEN TO REPLACE IT";
            } else {
                state.name = name;
            }
            state.writable = true;
            state.loaded = true;
        }
        onLoadFailed: function(error) {
            if (state.loaded)
                return;
            state.writable = error === FileViewError.FileNotFound;
            state.status = state.writable ? "" : "DISPLAY PREFERENCE NOT READABLE";
            state.loaded = true;
        }
        onSaved: {
            if (state.pending === null)
                return;
            state.name = state.pending;
            state.pending = null;
            state.status = "";
        }
        onSaveFailed: function(error) {
            state.pending = null;
            state.status = "DISPLAY PREFERENCE NOT SAVED";
        }
    }
}
