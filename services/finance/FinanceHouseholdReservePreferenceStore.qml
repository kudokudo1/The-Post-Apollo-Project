import QtQuick
import Quickshell
import Quickshell.Io

// FinanceW FP1k: one optional percentage per local context label.
// Same Linux login, not separately authenticated household identities.
Scope {
    id: store
    property string contextId: "mine"
    property bool monitoring: false
    property int marginPercent: 100
    // Provenance from the verified local response, not the current preview.
    property bool savedOnDisk: false
    property int revision: 0
    property string state: "idle" // idle, loading, pending, ready, failed
    property string message: "RESERVE PREFERENCE NOT LOADED"
    property string inputFrame: ""
    property string output: ""
    property string activeAction: ""
    property string submittedContext: ""
    property bool pendingReload: false
    // Explicit reload only. A serialized worker and its own validated
    // result settle this presentation, never the shared write state.
    property string readbackPhase:"idle"
    property bool manualReadback:false
    function cancelReadback() {
        if (manualReadback) readbackPhase="cancelled";
        else if (readbackPhase!=="cancelled") readbackPhase="idle";
        manualReadback=false;
    }
    signal preferenceLoaded()
    signal preferenceSaved()
    signal preferenceReset()
    signal preferenceUnavailable()

    function validContext() {
        return /^(mine|shared|mom|granny|family)$/.test(contextId);
    }
    function clearView() {
        marginPercent=100;
        savedOnDisk=false;
        revision=0;
        state="idle";
        message="RESERVE PREFERENCE NOT LOADED";
    }
    onContextIdChanged: {
        cancelReadback();
        clearView();
        if (monitoring) refresh();
    }
    onMonitoringChanged: {
        cancelReadback();
        if (monitoring) refresh();
        else clearView();
    }
    Component.onCompleted: {
        if (monitoring) refresh();
    }
    function refresh(explicitReadback=false) {
        if (explicitReadback && (activeAction!=="" || worker.running)) return false;
        if (!monitoring || !validContext()) return false;
        marginPercent=100;
        savedOnDisk=false;
        revision=0;
        if (worker.running || activeAction!=="" || state==="pending" || state==="loading") {
            if (explicitReadback) return false;
            pendingReload=true;
            state="loading";
            message="WAITING FOR SELECTED CONTEXT";
            return false;
        }
        return invoke({action:"list",contextId:contextId},explicitReadback);
    }
    function invoke(command,explicitReadback=false) {
        if (!monitoring || !validContext() || worker.running || activeAction!==""
                || state==="loading" || state==="pending") return false;
        submittedContext=contextId;
        activeAction=command.action;
        manualReadback=explicitReadback && command.action==="list";
        if (manualReadback) readbackPhase="running";
        else if (command.action!=="list") readbackPhase="idle";
        output="";
        inputFrame=JSON.stringify(command)+"\n";
        state=command.action==="list"?"loading":"pending";
        message=command.action==="list"
            ?"READING RESERVE PREFERENCE":"SAVING RESERVE PREFERENCE";
        worker.exec({
            command:["/usr/bin/python3","-B",
                Quickshell.shellPath("scripts/finance/household_reserve_preference_store.py")],
            environment: ({ACTUAL_PASSWORD_FILE:null,ACTUAL_SYNC_ID:null,
                ACTUAL_SERVER_URL:null,ACTUAL_SYNC_ID_FILE:null})
        });
        return true;
    }
    function save(percent) {
        if (!monitoring || state!=="ready" ||
            [100,110,125].indexOf(percent)<0) return false;
        return invoke({action:"save",contextId:contextId,
            expectedRevision:revision,marginPercent:percent});
    }
    function reset() {
        if (!monitoring || state!=="ready") return false;
        return invoke({action:"reset",contextId:contextId,
            expectedRevision:revision});
    }

    Process {
        id: worker
        stdinEnabled: true
        onStarted: {
            if (store.inputFrame) {
                worker.write(store.inputFrame);
                store.inputFrame="";
            }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                const prefix="FINANCEW_RESERVE_PREF_RESULT ";
                const lines=String(text || "").split(/\r?\n/);
                for(let i=0;i<lines.length;i++) {
                    if(lines[i].startsWith(prefix))
                        store.output=lines[i].slice(prefix.length);
                }
            }
        }
        onExited: function(exitCode,exitStatus) {
            Qt.callLater(function() {
                const same=store.monitoring
                    && store.submittedContext===store.contextId
                    && !(store.activeAction==="list" && store.pendingReload);
                let accepted=false;
                if(exitCode===0 && same && store.output) {
                    try {
                        const doc=JSON.parse(store.output);
                        if(doc && doc.source==="LOCAL_OPERATOR_RESERVE_PREFS"
                                && doc.identityVerified===false
                                && doc.bankVerified===false
                                && doc.version===1
                                && doc.contextId===store.contextId
                                && Number.isSafeInteger(doc.revision)
                                && doc.revision>=0
                                && typeof doc.savedOnDisk==="boolean"
                                && doc.savedOnDisk===(doc.revision>0)
                                && [100,110,125].indexOf(doc.marginPercent)>=0) {
                            store.marginPercent=doc.marginPercent;
                            store.savedOnDisk=doc.savedOnDisk;
                            store.revision=doc.revision;
                            store.state="ready";
                            store.message="LOCAL PREFERENCE // NOT BANK VERIFIED";
                            accepted=true;
                            if(store.activeAction==="list")
                                store.preferenceLoaded();
                            if(store.activeAction==="save")
                                store.preferenceSaved();
                            if(store.activeAction==="reset")
                                store.preferenceReset();
                        }
                    } catch(error) { /* Refuse, do not log personal content. */ }
                }
                if(!accepted && same) {
                    store.marginPercent=100;
                    store.savedOnDisk=false;
                    store.state="failed";
                    store.message="PREFERENCE STORE UNAVAILABLE // REFRESH BEFORE RETRY";
                    // Do not silently overwrite or fall back to a saved guess.
                    store.revision=0;
                    store.preferenceUnavailable();
                }
                if (store.manualReadback) {
                    store.readbackPhase=same && !store.pendingReload
                        ? (accepted?"success":"failure") : "cancelled";
                    store.manualReadback=false;
                }
                store.output="";
                store.activeAction="";
                if(store.pendingReload || (store.monitoring && !same)) {
                    store.pendingReload=false;
                    store.state="idle";
                    store.refresh();
                }
            });
        }
    }
}
