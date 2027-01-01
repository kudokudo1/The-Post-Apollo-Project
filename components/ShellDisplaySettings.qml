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
    // Native layer-shell windows with retained shader-backed items cannot
    // safely migrate between QScreens on the installed Qt/Quickshell. A
    // settings write changes the *next* launch choice, never this scene.
    readonly property bool pendingApplication: state.loaded && state.name !== state.appliedPreference
    readonly property string appliedOutputName: state.appliedOutputName
    readonly property var initialCandidate: state.loaded
        ? DisplayPolicy.resolve(outputs, state.appliedPreference) : null
    readonly property var effectiveOutput: state.loaded && state.appliedOutputName !== ""
        ? DisplayPolicy.resolve(outputs, state.appliedOutputName) : null
    onInitialCandidateChanged: Qt.callLater(captureInitialOutput)
    function captureInitialOutput() {
        if (state.loaded && state.appliedOutputName === "" && initialCandidate)
            state.appliedOutputName = initialCandidate.name;
    }
    readonly property string statusText: state.status !== "" ? state.status
        : saving ? "SAVING DISPLAY PREFERENCE"
        : !state.loaded ? "READING DISPLAY PREFERENCE"
        : pendingApplication ? "SAVED // APPLIES NEXT SHELL RELOAD"
        : !effectiveOutput ? (state.appliedOutputName !== "" || state.appliedPreference !== "" ? "APPLIED SCREEN IS OFFLINE"
                                               : "NO SCREEN AT THE DESKTOP ORIGIN")
        : state.appliedPreference === "" ? "AUTOMATIC" : "PREFERRED SCREEN"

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
        property string appliedPreference: ""
        property string appliedOutputName: ""
        property var pending: null
        property string status: ""
    }

    // Read one tiny local preference before first mapping. Writes happen
    // only in response to an explicit UI choice and commit on save receipt.
    Component.onCompleted: { settingsFile.text(); Qt.callLater(captureInitialOutput); }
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
                state.appliedPreference = name;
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
