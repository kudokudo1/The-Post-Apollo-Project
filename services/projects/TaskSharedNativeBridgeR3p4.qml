import QtQuick
import Quickshell
import Quickshell.Io
import "TaskSqliteSnapshotLifecycleM10z.js" as Lifecycle

// Shared native transport for disposable fixtures and the independently
// installed production host. No production singleton mount in this milestone.
Scope {
    id: bridge
    property string fixturePath: ""
    property var ownedReview: null
    readonly property bool ownedMode: ownedReview!==null
    readonly property bool armed: String(Quickshell.env("GITHUB_ACTIONS") || "")==="true"
        && String(Quickshell.env("POST_APOLLO_R3M1_DISPOSABLE_CI") || "")==="1"
    // Selection is not administrative activation or write authorization.
    readonly property bool productionActivation: false
    property bool productionSelected: false
    property string productionDataDirectory: ""
    property var productionReview: null
    property string productionReviewError: ""
    readonly property bool productionReviewAvailable: productionSelected && !host.running
        && hostStopped && !inspectionPending && !inspector.running
        && (failed || !started)
    readonly property bool productionReviewPending: productionSelected && inspectionPending
    property var snapshot: ({state:"loading",writable:false,items:[],projects:[],total:0,remaining:0})
    readonly property string storageState: snapshot.state
    property var folderReceipts: ({})
    readonly property var folderReceipt: folderReceipts["p1"] || null
    property var extraFolderStores: ({})
    property var pendingFolderStore: null
    property var imported: null
    property var reviewed: null
    property string pendingReviewMethod: ""
    signal reviewCompleted(var data)
    property int revision: -1
    property string digest: ""
    property string session: ""
    property int awaiting: -1
    property int nextId: 1
    property bool failed: false
    property bool started: false
    property bool hostStopped: true
    property string historyDigest: ""
    property var interruptionReport: null
    property var inspectionFlight: Lifecycle.idle()
    property bool inspectionPending: false
    property var admissionTarget: null
    property string priorSession: ""
    property string fixtureFaultPhase: ""
    readonly property bool reviewAvailable: !productionSelected && !ownedMode && failed && hostStopped && !inspectionPending && !inspector.running
        && revision>=0 && /^[0-9a-f]{64}$/.test(historyDigest)
    readonly property bool ready: !failed && awaiting===-1 && snapshot.writable===true && (!productionSelected || host.running)
    function fail(reason) {
        if(failed)return
        failed=true;awaiting=-1;deadline.stop()
        admissionTarget=null;interruptionReport=null;productionReview=null
        reviewed=null;pendingReviewMethod=""
        snapshot=Object.assign({},snapshot,{state:"error",writable:false,error:reason})
        folderReceipts=({})
        pendingFolderStore=null
        folderStore.completed(JSON.stringify({ok:false,error:reason}))
        for(const key of Object.keys(extraFolderStores))
            extraFolderStores[key].completed(JSON.stringify({ok:false,error:reason}))
        if(host.running)host.running=false
    }
    function start() {
        if(productionSelected || started || failed)return false
        if(!armed || !/^\/[^\n]+\/tasks-r3l3-[A-Za-z0-9_-]+\/hierarchy-r3c2\.db$/.test(fixturePath)
                || fixturePath.includes("/../")){fail("FIXTURE_ONLY");return false}
        if(fixtureFaultPhase!=="" && (String(Quickshell.env("POST_APOLLO_R3M4C_FAULT_CI")||"")!=="1"
                || !["before_commit","after_commit"].includes(fixtureFaultPhase))){
            fail("FAULT_FIXTURE_ONLY");return false
        }
        if(ownedMode){
            const p=ownedReview
            if(String(Quickshell.env("POST_APOLLO_R3P3B_DISPOSABLE_CI")||"")!=="1"
                || fixtureFaultPhase!=="" || !p || p.confirmed!==true
                || !/^[0-9a-f]{64}$/.test(p.sourceDigest) || !p.identity
                || !Number.isSafeInteger(p.identity.revision) || p.identity.revision<0
                || !/^[0-9a-f]{64}$/.test(p.identity.digest)
                || !/^[0-9a-f]{64}$/.test(p.identity.historyDigest)){
                fail("EXACT_OWNED_REVIEW_REQUIRED");return false
            }
            admissionTarget=JSON.parse(JSON.stringify(p.identity))
        }
        launch(fixtureFaultPhase?["fault",fixtureFaultPhase]:[])
        return true
    }
    function hostCommand(extra) {
        if(productionSelected)
            return ["/usr/bin/python3","-B","-I",
                "/var/lib/post-apollo/tasks-release/services/projects/TaskProductionHost.py"].concat(extra)
        if(ownedMode)
            return ["/usr/bin/python3","-B","-I",
                Quickshell.shellPath("services/projects/TaskOwnedProcessCandidateR3p3b.py"),
                "--rehearse",fixturePath.slice(0,fixturePath.lastIndexOf("/")),JSON.stringify(ownedReview)]
        return ["/usr/bin/python3","-B","-I",
            Quickshell.shellPath("tests/tasks/fixtures/TaskSharedProcessHostR3m1.py"),fixturePath].concat(extra)
    }
    function launch(extra) {
        if(productionSelected && (!admissionTarget || extra[0]!=="--serve-for"))return
        started=true;hostStopped=false;awaiting=0;deadline.restart()
        host.exec(hostCommand(extra))
    }
    function exactProductionIdentity(p) {
        return p && Object.keys(p).sort().join(",")==="digest,historyDigest,revision"
            && Number.isSafeInteger(p.revision) && p.revision>=0
            && typeof p.digest==="string" && /^[0-9a-f]{64}$/.test(p.digest)
            && typeof p.historyDigest==="string" && /^[0-9a-f]{64}$/.test(p.historyDigest)
    }
    function inspectProduction() {
        if(!productionReviewAvailable || ownedMode || fixturePath!=="" || fixtureFaultPhase!==""
                || !productionDataDirectory.startsWith("/"))return false
        const flight=Lifecycle.begin(inspectionFlight)
        if(!flight)return false
        productionReview=null;productionReviewError=""
        inspectionFlight=flight;inspectionPending=true
        inspectionDeadline.restart()
        inspector.exec(hostCommand(["--inspect-for",productionDataDirectory]))
        return true
    }
    function acceptProductionInspection(outcome) {
        if(outcome.kind!=="response" || outcome.text.length>16384){
            productionReviewError="PRODUCTION_INSPECTION_REFUSED";return
        }
        try {
            const p=JSON.parse(outcome.text)
            if(!p || !["INITIAL_REVIEW","CLEAN_REVIEW","OWNER_EXIT_REVIEW",
                "INTERRUPTED_BASELINE","INTERRUPTED_SUCCESSOR_UNATTRIBUTED"].includes(p.status)
                || !p.review || p.review.confirmed!==false || !exactProductionIdentity(p.review.identity)
                || ["writeReady","savedAcknowledged","replayAuthorized","attributionProven"].some(k=>p[k]!==false))
                throw Error("INVALID_INSPECTION")
            // Older pinned hosts omit preview. Keep the verified identity
            // usable for explicit review, without inventing an empty list.
            if (p.preview !== undefined) {
                const v = p.preview;
                if (!["INITIAL_REVIEW","CLEAN_REVIEW","OWNER_EXIT_REVIEW"].includes(p.status)
                        || !v || v.writable !== false || !Number.isSafeInteger(v.total) || v.total < 0
                        || !Array.isArray(v.items) || v.items.length > 48 || v.items.length > v.total
                        || (v.total > 0 && v.items.length === 0)
                        || !v.items.every(t => t && typeof t.title === "string" && t.title.length > 0
                            && t.title.length <= 512 && typeof t.done === "boolean")) {
                    delete p.preview;
                } else {
                    p.preview = {writable:false,total:v.total,items:v.items.map(t => ({title:t.title,done:t.done}))};
                }
            }
            productionReview=JSON.parse(JSON.stringify(p))
        }catch(e){productionReviewError="INVALID_PRODUCTION_INSPECTION"}
    }
    function confirmProductionReview(observed,confirmed) {
        const p=productionReview
        if(!productionReviewAvailable || confirmed!==true || !p || !exactProductionIdentity(observed)
                || observed.revision!==p.review.identity.revision || observed.digest!==p.review.identity.digest
                || observed.historyDigest!==p.review.identity.historyDigest
                || ownedMode || fixturePath!=="" || fixtureFaultPhase!=="")return false
        admissionTarget=JSON.parse(JSON.stringify(p.review.identity))
        priorSession=session
        productionReview=null;productionReviewError=""
        failed=false;nextId=1;session=""
        snapshot=Object.assign({},snapshot,{state:"loading",writable:false})
        launch(["--serve-for",productionDataDirectory,
                JSON.stringify({confirmed:true,identity:admissionTarget})])
        return true
    }
    function inspectInterruption() {
        if(!reviewAvailable)return false
        interruptionReport=null
        const flight=Lifecycle.begin(inspectionFlight)
        if(!flight)return false
        inspectionFlight=flight
        inspectionPending=true
        inspectionDeadline.restart()
        inspector.exec(hostCommand(["inspect",JSON.stringify({revision:revision,digest:digest,
                                                             historyDigest:historyDigest})]))
        return true
    }
    function settleInspection() {
        if(!inspectionPending)return
        const outcome=Lifecycle.outcome(inspectionFlight)
        if(outcome.kind==="waiting" || outcome.kind==="idle")return
        inspectionPending=false;inspectionDeadline.stop()
        inspectionFlight=Lifecycle.settle(inspectionFlight)
        if(productionSelected){acceptProductionInspection(outcome);return}
        if(outcome.kind!=="response" || outcome.text.length>16384)return
        try {
            const p=JSON.parse(outcome.text)
            if(!p || !["BASELINE_OBSERVED","SUCCESSOR_OBSERVED_UNATTRIBUTED",
                "DIVERGED_OR_UNVERIFIED_SUCCESSOR","UNVERIFIED_DATABASE","INVALID_REVIEW_INPUT"].includes(p.status)
                || p.manualReviewRequired!==true || ["writeReady","savedAcknowledged","clearDraft",
                    "replayAuthorized","attributionProven"].some(k=>p[k]!==false))return
            interruptionReport=p
        }catch(e){}
    }
    function readmit(observed,confirmed) {
        const p=interruptionReport
        if(!reviewAvailable || confirmed!==true || !p || !p.observed || !observed
            || !["BASELINE_OBSERVED","SUCCESSOR_OBSERVED_UNATTRIBUTED"].includes(p.status)
            || observed.revision!==p.observed.revision || observed.digest!==p.observed.digest
            || observed.historyDigest!==p.observed.historyDigest)return false
        admissionTarget=JSON.parse(JSON.stringify(p.observed))
        priorSession=session
        interruptionReport=null
        failed=false;nextId=1;session=""
        snapshot=Object.assign({},snapshot,{state:"loading",writable:false})
        launch(["resume",JSON.stringify(admissionTarget)])
        return true
    }
    function send(surface,method,args) {
        if(!ready || !host.running || nextId>=2147483647)return false
        const q={protocol:1,session:session,id:nextId,surface:surface,method:method,
                 revision:revision,digest:digest,args:args}
        const wire=JSON.stringify(q)
        if(wire.length>65536)return false
        awaiting=nextId++
        imported=null
        reviewed=null
        pendingReviewMethod=surface==="RECOVERY_REVIEW"?method:""
        snapshot=Object.assign({},snapshot,{state:pendingReviewMethod?"loading":"saving",writable:false})
        deadline.restart()
        host.write(wire+"\n")
        return true
    }
    function accept(line) {
        if(failed)return
        try {
            if(awaiting<0 || line.length>2097152)throw Error("UNEXPECTED_OUTPUT")
            const r=JSON.parse(line)
            if(r.protocol!==1 || r.id!==awaiting || typeof r.ok!=="boolean"
                || !/^[0-9a-f]{48}$/.test(r.session)
                || (awaiting!==0 && r.session!==session))throw Error("INVALID_REPLY")
            if(!r.ok){fail("WRITE_NOT_CONFIRMED");return}
            const p=r.packet
            const isReview=pendingReviewMethod!==""
            if(!p || !Number.isSafeInteger(p.revision) || p.revision<0
                || !/^[0-9a-f]{64}$/.test(p.digest) || !/^[0-9a-f]{64}$/.test(p.historyDigest)
                || (isReview && (p.revision!==revision || p.digest!==digest))
                || (!isReview && awaiting!==0 && (p.revision!==revision+1 || p.digest===digest))
                || !p.snapshot || p.snapshot.writable!==false
                || !["ready","empty"].includes(p.snapshot.state)
                || !Array.isArray(p.snapshot.items) || !Array.isArray(p.snapshot.projects)
                || !p.folders || typeof p.folders!=="object" || Array.isArray(p.folders))
                throw Error("INVALID_SNAPSHOT")
            const projectIds=p.snapshot.projects.map(x=>x.id).sort()
            if(JSON.stringify(Object.keys(p.folders).sort())!==JSON.stringify(projectIds))
                throw Error("INVALID_PROJECT_RECEIPTS")
            for(const id of projectIds){
                const f=p.folders[id]
                if(!/^p[1-9][0-9]*$/.test(id) || !f || f.projectId!==id
                    || f.revision!==p.revision || f.digest!==p.digest || f.writeReady!==false
                    || !f.state || !Array.isArray(f.state.nodes)
                    || !Number.isInteger(f.undo) || !Number.isInteger(f.redo))
                    throw Error("INVALID_FOLDER_RECEIPT")
            }
            if(isReview && (!r.review || r.review.method!==pendingReviewMethod
                    || r.review.revision!==revision || r.review.digest!==digest
                    || r.review.scope!=="ALL_LOCAL_TASKS" || r.review.writeReady!==false
                    || !/^[0-9a-f]{64}$/.test(r.review.targetDigest)))throw Error("INVALID_REVIEW")
            if(!isReview && r.review!==undefined)throw Error("UNSOLICITED_REVIEW")
            if(admissionTarget && (awaiting!==0 || r.session===priorSession
                || p.revision!==admissionTarget.revision || p.digest!==admissionTarget.digest
                || p.historyDigest!==admissionTarget.historyDigest))throw Error("READMISSION_CHANGED")
            admissionTarget=null
            session=r.session;revision=p.revision;digest=p.digest;historyDigest=p.historyDigest
            awaiting=-1;pendingReviewMethod="";deadline.stop()
            // The exact reviewed host session provides the initial packet.
            // UI write readiness is scoped to that live session, not a disk snapshot.
            folderReceipts=p.folders
            imported=r.imported || null
            snapshot=Object.assign({},p.snapshot,{writable:true})
            if(isReview) {
                reviewed=r.review
                reviewCompleted(reviewed)
            } else publishFolders()
        } catch(e){fail("INVALID_REPLY")}
    }
    // Reload is not a legacy fallback. A lost session requires review.
    readonly property bool reloadAvailable:false
    function reloadFromDisk(){return false}
    function addTask(title){return send("HUB","addTask",{title:title})}
    function renameTask(id,title){return send("HUB","renameTask",{id:id,title:title})}
    function setTaskDone(id,done){return send("HUB","setTaskDone",{id:id,done:done})}
    function removeTask(id,confirmed){return send("HUB","removeTask",{id:id,confirmed:confirmed})}
    function createProject(name){return send("PROJECTS","createProject",{name:name})}
    function renameProject(id,name){return send("PROJECTS","renameProject",{id:id,name:name})}
    function deleteProject(id,confirmed){return send("PROJECTS","deleteProject",{id:id,confirmed:confirmed})}
    function assignTaskProject(taskId,projectId){return send("PROJECTS","assignTaskProject",{taskId:taskId,projectId:projectId})}
    function updateTaskDetails(id,priority,description,dueDate){
        return send("PLANNER","updateTaskDetails",{id:id,priority:priority,description:description,dueDate:dueDate})
    }
    function requestRecovery(method) {
        if(!["undoShared","redoShared"].includes(method))return false
        return send("RECOVERY_REVIEW",method,{})
    }
    function confirmRecovery(request) {
        const p=reviewed
        if(!ready || !p || !request || request.surface!=="RECOVERY"
                || request.method!==p.method || request.revision!==revision
                || request.digest!==digest || p.revision!==revision || p.digest!==digest
                || !request.args || request.args.confirmed!==true
                || request.args.targetDigest!==p.targetDigest)return false
        return send("RECOVERY",request.method,{confirmed:true,targetDigest:p.targetDigest})
    }
    function importNoteTasks(batch) {
        return send("NOTES","importNoteTasks",{batch:batch})
            ? {ok:true} : {ok:false,reason:"WRITE_NOT_ADMITTED"}
    }
    // A distinct object binds deferred edits to their original project.
    // Read-only projection updates are never acknowledgments of edits.
    component ProjectFacade: QtObject {
        id: scoped
        property string projectId: ""
        readonly property bool admissionReady: bridge.ready && !!bridge.folderReceipts[projectId]
        signal completed(string wire)
        signal snapshotUpdated(var data)
        function requestSnapshot() {
            const p=bridge.folderReceipts[projectId]
            if(admissionReady && p)completed(JSON.stringify({ok:true,snapshot:p}))
            else if(bridge.ready)completed(JSON.stringify({ok:false,error:"PROJECT_UNAVAILABLE"}))
        }
        function requestEdit(revision,digest,wire) {
            if(!admissionReady || revision!==bridge.revision || digest!==bridge.digest
                || bridge.pendingFolderStore!==null)return false
            try {
                const command=JSON.parse(wire)
                if(!bridge.send("FOLDER","edit",{projectId:projectId,command:command}))return false
                bridge.pendingFolderStore=scoped
                return true
            } catch(e){return false}
        }
    }
    property QtObject folderStore: ProjectFacade { projectId:"p1" }
    Component {id: facadeFactory;ProjectFacade {}}
    function folderStoreFor(projectId) {
        if(projectId==="p1")return folderStore
        const key=typeof projectId==="string" && /^p[1-9][0-9]*$/.test(projectId)?projectId:""
        if(!Object.prototype.hasOwnProperty.call(extraFolderStores,key)){
            const scoped=facadeFactory.createObject(bridge,{projectId:key})
            if(!scoped)return null
            extraFolderStores[key]=scoped
        }
        return extraFolderStores[key]
    }
    function publishFolders() {
        const pending=pendingFolderStore
        pendingFolderStore=null
        const stores=[folderStore].concat(Object.keys(extraFolderStores).map(k=>extraFolderStores[k]))
        for(const scoped of stores){
            const p=folderReceipts[scoped.projectId] || null
            if(scoped===pending)
                scoped.completed(JSON.stringify(p?{ok:true,snapshot:p}:{ok:false,error:"PROJECT_UNAVAILABLE"}))
            else scoped.snapshotUpdated(p)
        }
    }
    // Separate named facade for the Planner's add method preserves route attribution.
    property QtObject plannerStore: QtObject {
        function addTask(title){return bridge.send("PLANNER","addTask",{title:title})}
        function updateTaskDetails(id,priority,description,dueDate){return bridge.updateTaskDetails(id,priority,description,dueDate)}
    }
    Timer {id: deadline;interval:8000;repeat:false;onTriggered:bridge.fail("HOST_TIMEOUT")}
    Timer {
        id:inspectionDeadline;interval:8000;repeat:false
        onTriggered:{
            // Cancel publication, but keep the flight active until both
            // process exit and stdout completion have been observed.
            bridge.inspectionFlight=Lifecycle.cancel(bridge.inspectionFlight)
            if(inspector.running)inspector.running=false
            bridge.settleInspection()
        }
    }
    Process {
        id:inspector
        stdout:StdioCollector {
            onStreamFinished:{
                if(bridge.inspectionPending){
                    bridge.inspectionFlight=Lifecycle.onStreamFinished(bridge.inspectionFlight,this.text)
                    bridge.settleInspection()
                }
            }
        }
        stderr:StdioCollector {}
        onExited:function(code,exitStatus){
            if(bridge.inspectionPending){
                bridge.inspectionFlight=Lifecycle.onExit(bridge.inspectionFlight,Number(code))
                bridge.settleInspection()
            }
        }
    }
    Process {
        id: host
        stdinEnabled:true
        stdout: SplitParser {splitMarker:"\n";onRead:function(line){bridge.accept(line)}}
        stderr: StdioCollector {}
        onExited:function(code,exitStatus){bridge.hostStopped=true;bridge.fail("HOST_EXITED")}
    }
}
