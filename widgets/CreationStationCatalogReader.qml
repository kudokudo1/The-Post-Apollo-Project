import QtQuick
import Quickshell
import Quickshell.Io

// One archive transport for both read-only browsing and explicit color
// preset publication. The Hologram revision-store owner alone writes data.
Item {
    id: reader
    property var snapshot: null
    property string state: "loading"
    property string readPhase: "idle"
    readonly property var readLifecycle: ({phase:readPhase,progress:-1})
    property bool responseStreamed: false
    property bool responseExited: false
    property int responseCode: -1
    property string notice: ""
    property var pending: null
    readonly property bool busy: pending!==null
    signal published(var result, var submitted)
    signal formOpened(var entry,var submitted)
    signal assetOpened(var entry,var submitted)
    function openAsset(ref,action) {
        if(!ref||!["load","discard-load","combine"].includes(action))return false;
        return submit({operation:"open-asset",ref:ref},action);
    }
    signal loadoutOpened(var entry)
    signal consumerPreviewed(var result,var submitted)
    function previewConsumer(ref,targetFamily) {
        return !!ref && typeof targetFamily==="string"
            && submit({operation:"preview-consumer",ref:ref,targetFamily:targetFamily});
    }
    function openLoadout(ref){return !!ref&&submit({operation:"open-loadout",ref:ref});}
    function openForm(ref,action) {
        if(!ref || !["load","discard-load","combine"].includes(action))return false;
        return submit({operation:"open-form",ref:ref},action);
    }
    property string pendingFormAction:""
    function read() { return submit({operation:"read"}); }
    function save(request) {
        if (!request || !["save","save-authoring","save-look","save-form","save-asset","save-loadout","save-loadout-edit","save-loadout-starter"].includes(request.operation)) return false;
        return submit(request);
    }
    function submit(request,formAction="") {
        if (busy || worker.running) return false;
        pending=JSON.parse(JSON.stringify(request));
        pendingFormAction=formAction;
        if(request.operation==="read") readPhase="running";
        responseStreamed=false; responseExited=false; responseCode=-1;
        notice="";
        worker.running=true;
        return true;
    }
    Component.onCompleted: read()
    Process {
        id: worker
        command: ["/usr/bin/python3","-B",Quickshell.shellPath("scripts/hologram/creation_archive.py")]
        stdinEnabled: true
        onStarted: worker.write(JSON.stringify(reader.pending)+"\n")
        stdout: StdioCollector { id: reply; onStreamFinished: {reader.responseStreamed=true;reader.settleResponse()} }
        onExited: function(code) {reader.responseCode=code;reader.responseExited=true;reader.settleResponse()}
    }
    function settleResponse() {
        if(!pending || !responseExited || !responseStreamed) return;
        const code=responseCode;
        const submitted=reader.pending;
        const formAction=reader.pendingFormAction;
        reader.pending=null;reader.pendingFormAction="";
        let result=null;
        try { result=JSON.parse(reply.text); } catch (error) {}
        if(code===0 && result?.ok===true && submitted?.operation==="preview-consumer"
                && result.preview?.kind==="hologram-consumer-preview") {
            reader.consumerPreviewed(result.preview,submitted);return;
        }
        if(code===0 && result?.ok===true && submitted?.operation==="open-loadout" && result.entry?.kind==="loadout"){
            reader.loadoutOpened(result.entry);return;
        }
        if(code===0 && result?.ok===true && submitted?.operation==="open-asset" && result.entry?.kind==="asset") {
            reader.assetOpened(result.entry,{ref:submitted.ref,action:formAction});return;
        }
        if(code===0 && result?.ok===true && submitted?.operation==="open-form" && result.entry?.kind==="form") {
            reader.formOpened(result.entry,{ref:submitted.ref,action:formAction});return;
        }
        if(code===0 && result?.ok===true && result.snapshot?.ok===true) {
            reader.snapshot=result.snapshot;
            reader.state="ready";
            if(submitted?.operation==="read") reader.readPhase=["ready","empty"].includes(result.snapshot.userStatus)?"success":"failure";
            if(["save","save-authoring","save-look","save-form","save-asset","save-loadout","save-loadout-edit","save-loadout-starter"].includes(submitted?.operation)) {
                reader.notice="SAVED // "+(result.displayName ?? result.published.id)+" R"+result.published.revision;
                reader.published(result,submitted);
            }
            return;
        }
        if(submitted?.operation==="read") { reader.state="unavailable"; reader.snapshot=null; reader.readPhase="failure"; }
        // Never retry a write automatically; refresh separately before
        // choosing another explicit Save if an outcome was uncertain.
        const reason=result?.reason ?? "OUTCOME_UNKNOWN_READ_STATE";
        reader.notice=reason==="NO_CHANGE"?"UNCHANGED // ALREADY SAVED"
            :reason==="PRESET_NAME_EXISTS"?"NAME EXISTS // CHOOSE ANOTHER NAME"
            :reason==="STALE_STATE"||reason==="STALE_SOURCE"?"ARCHIVE CHANGED // REFRESH"
            :reason==="OUTCOME_UNKNOWN_READ_STATE"?"OUTCOME UNKNOWN // REFRESH"
            :reason==="UNSAFE_DATA_PARENT"||reason==="UNSAFE_OR_UNAVAILABLE_STORAGE"?"LOCAL ARCHIVE UNAVAILABLE // "+reason
            :reason;
    }
}
