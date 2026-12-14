import QtQuick
import Quickshell

// Local presentation preferences only. Mount this against the exact live
// ForestW owner and actual compact recipient. Never attach an audio lease,
// launch a provider, or write a second preference store.
Scope {
    id: root
    property var owner: null
    property var surfaceView: null
    property bool hostActive: false
    property var verifyRecipient: null
    readonly property var sourceObservation: owner ? owner.cherryPreferenceObservation : null
    readonly property var sourceModelEvidence: owner ? owner.cherryModelEvidence || null : null
    Binding {
        target: root.surfaceView
        property: "settingsModelEvidence"
        when: !!root.surfaceView
        value: root.initialized && root.surfaceView && root.surfaceView.preferenceScope==="MODELS"
            && root.recipientCurrent(root.owner,root.surfaceView) ? root.sourceModelEvidence : null
    }
    Binding {
        target: root.surfaceView
        property: "settingsModelScanAvailable"
        when: !!root.surfaceView
        value: root.initialized && root.surfaceView && root.surfaceView.preferenceScope==="MODELS"
            && root.recipientCurrent(root.owner,root.surfaceView) && !!root.sourceModelEvidence
            && !root.sourceModelEvidence.inventoryScanning && !root.sourceModelEvidence.residencyScanning
            && typeof root.owner.requestCherryModelScan==="function"
    }
    function requestModelScan(name) {
        const o=owner,v=surfaceView;
        if (!initialized || !v || v.preferenceScope!=="MODELS" || !recipientCurrent(o,v)
                || typeof o.requestCherryModelScan!=="function") return false;
        try { return o.requestCherryModelScan(name,()=>root.recipientCurrent(o,v)
            && v.preferenceScope==="MODELS")===true; } catch (_) { return false; }
    }
    property var boundOwner: null
    property var boundView: null
    property var boundSource: null
    property var ticket: null
    property var installedVerifier: null
    property double viewGeneration: -1
    property string boundScope: ""
    function scopeActions(scope) {
        return scope==="MODELS" ? ["SMALL","BIG","FORM","LOAD","SAVE","CLEAR_SMALL","CLEAR_BIG"]
            : scope==="COFFEE" ? ["REASONING","SPOKEN_REPLIES"]
            : scope==="VOICE" ? ["SPOKEN_REPLIES"] : [];
    }
    property bool initialized: false
    property bool synchronizing: false

    function recipientCurrent(o,v) {
        if (!hostActive || !o || o!==owner || !v || v!==surfaceView
                || !v.visible || !scopeActions(v.preferenceScope).length
                || typeof verifyRecipient!=="function") return false;
        try { return verifyRecipient(o,v)===true; }
        catch (_) { return false; }
    }
    // Mirror the full Forest's explicit popup-open B0 refresh, without
    // opening its menu or granting inference, audio or preference writes.
    function refreshModelInventory() {
        const o=owner,v=surfaceView;
        if (!initialized || !v || v.preferenceScope!=="MODELS"
                || !recipientCurrent(o,v)
                || typeof o.refreshLocalModelEvidence!=="function") return false;
        try { return o.refreshLocalModelEvidence()===true; }
        catch (_) { return false; }
    }
    function current(token,revision,tree,action) {
        const o=boundOwner,v=boundView,s=boundSource;
        return !!token && token===ticket && !!s && s===sourceObservation
            && tree==="CHERRY" && revision===s.revision
            && boundScope===v.preferenceScope && scopeActions(boundScope).indexOf(action)>=0
            && (action!=="SPOKEN_REPLIES" || (s.trees && s.trees.CHERRY
                && typeof s.trees.CHERRY.spokenReplies==="boolean"))
            && s.actions.indexOf(action)>=0 && recipientCurrent(o,v)
            && boundOwner===o && boundView===v && boundSource===s
            && ticket===token && s===sourceObservation
            && v.settingsGeneration===viewGeneration
            && v.settingsObservationCurrent && v.settingsObservation===token
            && v.verifySettingsObservation===installedVerifier;
    }
    function verify(token,revision,tree,action) {
        if (!current(token,revision,tree,action)) return false;
        const o=boundOwner,s=boundSource;
        try {
            return o.verifyCherryPreference(s,revision,tree,action,function(obs,r,tr,a) {
                return obs===s && r===revision && tr===tree && a===action
                    && root.current(token,r,tr,a);
            })===true && current(token,revision,tree,action);
        } catch (_) { return false; }
    }
    function request(token,revision,action,value) {
        if (!verify(token,revision,"CHERRY",action)) return false;
        const o=boundOwner,s=boundSource;
        let accepted=false;
        try {
            accepted=o.requestCherryPreference(s,revision,action,value,function(obs,r,tr,a) {
                return obs===s && r===revision && tr==="CHERRY" && a===action
                    && root.current(token,r,tr,a);
            })===true;
        } catch (_) {}
        refresh();
        return accepted;
    }
    function retire() {
        const v=boundView,verifier=installedVerifier,old=ticket;
        boundOwner=null; boundView=null; boundSource=null; ticket=null;
        installedVerifier=null; viewGeneration=-1; boundScope="";
        // Do not retire an observation installed by a different owner.
        if (v && verifier && v.verifySettingsObservation===verifier) {
            if (v.settingsObservation===old) v.retireSettingsObservation();
            v.verifySettingsObservation=null;
        }
    }
    function refresh() {
        if (!initialized || synchronizing) return false;
        synchronizing=true;
        try {
            const o=owner,v=surfaceView,s=sourceObservation;
            if (!recipientCurrent(o,v) || !s || !Number.isSafeInteger(s.revision)
                    || s.revision<0 || !Array.isArray(s.actions) || !Array.isArray(s.models)
                    || typeof o.verifyCherryPreference!=="function"
                    || typeof o.requestCherryPreference!=="function") {
                retire(); return false;
            }
            if (boundOwner===o && boundView===v && boundSource===s && ticket
                    && v.settingsObservation===ticket && v.settingsObservationCurrent
                    && v.settingsGeneration===viewGeneration && boundScope===v.preferenceScope
                    && v.verifySettingsObservation===installedVerifier) return true;
            retire();
            if (!recipientCurrent(o,v) || o!==owner || v!==surfaceView
                    || s!==sourceObservation || v.settingsObservation
                    || v.verifySettingsObservation) return false;
            boundOwner=o; boundView=v; boundSource=s; boundScope=v.preferenceScope;
            ticket=Object.freeze({});
            installedVerifier=function(obs,rev,tree,action) {
                return root.verify(obs,rev,tree,action);
            };
            viewGeneration=v.settingsGeneration;
            v.verifySettingsObservation=installedVerifier;
            v.settingsObservation=ticket;
            v.settingsTrees=s.trees;
            v.settingsRevision=s.revision;
            v.settingsInventoryStatus=s.inventoryStatus;
            v.settingsModels=s.models;
            const spokenKnown=!!s.trees && !!s.trees.CHERRY
                && typeof s.trees.CHERRY.spokenReplies==="boolean";
            v.settingsSpokenReplies=spokenKnown && s.trees.CHERRY.spokenReplies===true;
            v.settingsAllowedActions=s.actions.filter(a=>scopeActions(boundScope).indexOf(a)>=0
                && (a!=="SPOKEN_REPLIES" || spokenKnown));
            v.settingsObservationCurrent=true;
            if (!recipientCurrent(o,v) || s!==sourceObservation || boundScope!==v.preferenceScope) {
                retire(); return false;
            }
            return true;
        } finally { synchronizing=false; }
    }
    onOwnerChanged: refresh()
    onSurfaceViewChanged: refresh()
    onHostActiveChanged: refresh()
    onVerifyRecipientChanged: refresh()
    onSourceObservationChanged: refresh()
    Component.onCompleted: { initialized=true; refresh(); }
    Component.onDestruction: { initialized=false; retire(); }
    Connections {
        target: root.surfaceView
        function onSurfaceChanged() { root.refresh(); }
        function onPreferenceScopeChanged() { root.refresh(); }
        function onModelInventoryRefreshRequested() { root.refreshModelInventory(); }
        function onModelScanRequested(name) { root.requestModelScan(name); }
        function onVisibleChanged() { root.refresh(); }
        function onSettingsPreferenceRequested(observation,revision,action,value) {
            root.request(observation,revision,action,value);
        }
    }
}
