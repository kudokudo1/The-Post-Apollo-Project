import QtQuick
import Quickshell
import Quickshell.Io
import "./widgets" as Widgets
import "./services/forest" as Runtime
import "./widgets/forest/ui2/ConversationViewLease.js" as Lease
import "./widgets/forest/ui2/SharedConversationProjection.js" as Projection
import "./widgets/ForestLocalRequestOwner.js" as Request
import "./widgets/forest/ui2/SharedConversationOwner.js" as SharedOwner
import "./widgets/forest/ui2" as SharedUI

// Hosted control-only interface witness. No real provider or native admission.
ShellRoot {
    id: test
    property int phase: 0
    property int ticks: 0
    property bool failed: false
    property bool importDone: false
    property var importOwner: null
    property var importSub: null
    property var importOriginal: null
    property bool importExited: false
    property bool importStreamed: false
    property int importExitCode: -1
    property string importOutput: ""
    function settleCherryImport() {
        if(!importExited||!importStreamed||importDone)return;
        let result=null;
        try{result=JSON.parse(importOutput);}catch(_){}
        test.check(importExitCode===0&&result&&result.text==="exact fixture text",
            "actual read-only helper returned exact fixture");
        test.check(cherry.finishTextImport(importOriginal,result)&&cherry.chatDraft==="exact fixture text",
            "actual reader inserted exact draft once");
        test.check(!cherry.finishTextImport(importOriginal,result)&&cherry.visibleAttachments.length===0,
            "reader result consumed once");
        importDone=true;cherry.viewLease=null;cherry.inputReady=false;
        if(!test.failed)console.info("FOREST_CHERRY_TEXT_IMPORT_PASS");
    }
    Process {
        id: reader
        stdinEnabled:true
        onStarted: {
            reader.write(JSON.stringify({url:test.importOriginal.url})+"\n");
        }
        stdout:StdioCollector {
            onStreamFinished:{test.importOutput=String(text);test.importStreamed=true;test.settleCherryImport();}
        }
        stderr:StdioCollector {}
        onExited:function(code,status){test.importExitCode=code;test.importExited=true;test.settleCherryImport();}
    }
    function beginCherryImport() {
        const b={ownerId:"fixture-import",sessionId:"fixture-import-session",treeKey:"cherry",revision:1,model:"fixture:local"};
        importOwner=SharedOwner.createOwner({},b,v=>v===cherry,v=>cherry.chatRevision);
        importSub=importOwner.client.subscribe(cherry);
        cherry.viewLease=importOwner.client.acquire(importSub);
        cherry.inputReady=true;
        cherry.allowedActions=["ATTACH","IMPORT_TEXT"];
        cherry.edit("");
        cherry.verifyImport=c=>importOwner.client.verifyDraft(importSub,c.lease,c.revision);
        const path=Quickshell.shellPath("cherry-import-fixture.txt");
        const url="file://"+path;
        test.check(cherry.requestFiles([url],cherry.captureInput(0,0)),"actual text fixture selected");
        cherry.textImportRequested.connect(function(req){
            test.check(req.url===url&&importOwner.client.verifyDraft(importSub,req.capture.lease,req.capture.revision),
                "mount authorizes only exact disposable file and current owner");
            test.importOriginal=req;
            reader.exec({command:["/usr/bin/python3","-I","-B",Quickshell.shellPath("scripts/forest/cherry_text_file.py")]});
        });
        test.check(cherry.beginTextImport(cherry.visibleAttachments[0].id,cherry.viewLease,"CHAT",0,0),
            "explicit import request");
    }
    readonly property string draft: "  Reply with READY.  "
    readonly property string actualDraft: "Reply with READY."
    readonly property string actualModel: "granite3.3:2b"
    function check(ok, reason) {
        if (!ok) { failed = true; console.error("FOREST_HOST_FAIL // " + reason); }
    }
    function find(item,name) {
        if (!item) return null;
        if (item.objectName === name) return item;
        for (const child of item.children || []) {
            const result = find(child,name);
            if (result) return result;
        }
        return null;
    }
    QtObject {
        id: heldHost
        property bool ready: true
        property double epoch: 0
        property int submits: 0
        function observe(v) { epoch = v === null ? 0 : v; return true; }
        function submit(model, prompt, e) {
            test.check(model === "fixture:local" && prompt === test.draft && e === epoch,
                "held host received exact original input");
            submits++; return "HELD";
        }
        function attach(c) { test.check(false,"held host must not attach"); return false; }
        function stop(c) { return false; }
        function withdraw(c) { return false; }
    }
    QtObject {
        id: controlHost
        property bool ready: true
        property double epoch: 0
        property int attaches: 0
        property int stops: 0
        property int withdrawals: 0
        property var correlation: ({token:"test-control-only"})
        signal observed(double epoch, var result)
        signal submissionFinished(double epoch, var result)
        signal attachmentFinished(double epoch, var correlation, bool acknowledged)
        signal snapshotReceived(double epoch, var correlation, var snapshot)
        signal cancellationFinished(double epoch, var result)
        signal stopFinished(double epoch, var correlation, bool stopped)
        signal fault(double epoch, var correlation)
        function observe(v) {
            epoch = v === null ? 0 : v;
            if (v === null) return true;
            const original = v;
            Qt.callLater(function() { controlHost.observed(original,true); });
            return "PENDING";
        }
        function submit(model,prompt,e) {
            test.check(model === "fixture:local" && prompt === test.draft && e === epoch,
                "accepted control host received exact original input");
            const original = e;
            Qt.callLater(function() { controlHost.submissionFinished(original,{accepted:true,correlation:controlHost.correlation}); });
            return "PENDING";
        }
        function attach(c) {
            const f = test.find(forest.contentItem,"forestRealLocalFeed");
            test.check(c === correlation && f && f.messages.length === 1
                && f.messages[0].body === test.draft,"feed attaches before ACK");
            attaches++;
            const original = epoch;
            Qt.callLater(function() { controlHost.attachmentFinished(original,c,true); });
            return "PENDING";
        }
        function stop(c) {
            stops++;
            const original = epoch;
            Qt.callLater(function() { controlHost.stopFinished(original,c,c === controlHost.correlation); });
            return "PENDING";
        }
        function withdraw(c) { withdrawals++; return c === correlation; }
    }
    Runtime.ForestRuntimeProcess {
        id: actualHost
        privateDirectory: Quickshell.shellPath("privateRealRuntime")
        onAttachmentFinished: test.check(false,"actual held child cannot attach")
        onSnapshotReceived: test.check(false,"actual held child cannot emit output")
        onFault: test.check(false,"actual held child fault")
    }
    property var cherryRuntimeOwner:null
    property var cherryRuntimeSub:null
    Runtime.ForestRuntimeProcess {
        id: cherryHost
        // Sequential second held witness after the original Forest child reaps.
        privateDirectory: Quickshell.shellPath("privateRealRuntime")
        onObserved:function(e,r){
            test.check(test.cherryRuntimeOwner.transport.observed(cherryHost,e,r),"Cherry original observed");
            cherry.conversationClient.refresh();
        }
        onSubmissionFinished:function(e,r){
            test.check(r==="HELD"&&!test.cherryRuntimeOwner.transport.submissionFinished(cherryHost,e,r),
                "Cherry actual child returns held, no response fabricated");
            cherry.conversationClient.refresh();
        }
        onAttachmentFinished:test.check(false,"held Cherry cannot attach")
        onSnapshotReceived:test.check(false,"held Cherry cannot emit output")
        onFault:test.check(false,"Cherry held child fault")
    }
    Widgets.ForestW { id: forest; menuOpen: true }
    // Two actual presentation clients, separate from existing ForestW.
    PanelWindow {
        width: 360
        height: 220
        visible: true
        SharedUI.SharedConversationClient { id: clientA; anchors.fill: parent }
    }
    PanelWindow {
        width: 360
        height: 220
        visible: true
        SharedUI.SharedConversationClient { id: clientB; anchors.fill: parent }
    }
    PanelWindow {
        width: 480
        height: 340
        visible: true
        SharedUI.CherryCompactSurface { id: cherry; anchors.fill:parent }
    }
    function verifyCherrySurface() {
        let actions=[];
        cherry.gestureRequested.connect(function(l,m,a,t,r){actions.push([m,a,t]);});
        const token={id:"held-fixture"};
        cherry.viewLease=token;cherry.inputReady=true;
        cherry.allowedActions=["SEND","READ","MIC","ATTACH","STOP_AUDIO"];
        cherry.edit("conversation draft");
        test.check(cherry.request("SEND",token,"CHAT"),"CHAT routes explicit SEND");
        test.check(cherry.selectSurface("VOICE"),"select one VOICE surface");
        cherry.edit("exact supplied text");
        test.check(!cherry.request("SEND",token,"VOICE")&&!cherry.request("READ",token,"CHAT"),
            "VOICE refuses inference and stale surface gesture");
        test.check(cherry.request("READ",token,"VOICE"),"VOICE routes exact read back");
        test.check(actions.length===2&&actions[1][2]==="exact supplied text","no implicit action or rewrite");
        cherry.selectSurface("CHAT");
        test.check(cherry.chatDraft==="conversation draft"&&cherry.voiceDraft==="exact supplied text",
            "independent drafts preserved on mode switch");
        let files=[];
        cherry.filesRequested.connect(function(l,m,u,r){files.push([m,u,r]);});
        const cap=cherry.captureInput(0,0);
        test.check(cherry.applyInput(cap,"prefix ")&&cherry.chatDraft==="prefix conversation draft","exact shared input insert");
        test.check(!cherry.applyInput(cap,"late"),"stale input revision refused");
        const fresh=cherry.captureInput(0,0);
        test.check(cherry.requestFiles(["file:///tmp/fixture.svg"],fresh)&&files.length===1,"local file intent only");
        test.check(!cherry.requestFiles(["https://example.invalid/a"],fresh),"remote file intent refused");
        // Selection callback uses same capture contract as drop. No desktop
        // picker invocation in this isolated hosted test.
        cherry.pickerCapture=fresh;
        test.check(cherry.acceptFileSelection(fresh,["file:///tmp/fixture.txt"])&&files.length===2,
            "explicit file selection emits local intent once");
        test.check(!cherry.acceptFileSelection(fresh,["file:///tmp/fixture.txt"]),
            "duplicate selection refused");
        test.check(cherry.visibleAttachments.length===2&&cherry.visibleAttachments[0].label==="fixture.svg",
            "unresolved selection labels displayed");
        test.check(!cherry.requestFiles(["file:///tmp/fixture.svg"],fresh),"duplicate selection refused");
        const removed=cherry.visibleAttachments[0].id;
        test.check(cherry.removeAttachment(removed,token,"CHAT")&&!cherry.removeAttachment(removed,token,"CHAT"),
            "one exact attachment removal");
        cherry.pickerCapture=fresh;
        cherry.selectSurface("VOICE");
        test.check(cherry.visibleAttachments.length===0,"VOICE has separate attachment selection");
        test.check(!cherry.applyInput(fresh,"foreign"),"stale surface insert refused");
        test.check(!cherry.acceptFileSelection(fresh,["file:///tmp/late.txt"]),"surface change retires picker selection");
        const voice=cherry.captureInput(0,5);
        test.check(cherry.applyInput(voice,"verbatim")&&cherry.voiceDraft==="verbatim supplied text","VOICE exact editable insertion");
        test.check(!cherry.edit("x".repeat(4097)),"bounded input refused");
        let inserts=[],replies=[];
        cherry.transcriptInsertRequested.connect(c=>inserts.push(c));
        cherry.replySpeakRequested.connect((l,r,n)=>replies.push(r));
        cherry.allowedActions=["INSERT_TRANSCRIPT","SPEAK_REPLY","READ","SEND","ATTACH"];
        const insertion=cherry.captureInput(0,8);
        test.check(cherry.currentCapture(insertion)&&insertion.from===0&&insertion.to===8,
            "exact current editor capture");
        test.check(!cherry.requestTranscript(insertion)&&inserts.length===0
            && !cherry.transcriptReviewPanel.ready,
            "bare transcript gesture refused without reviewed owner reference");
        cherry.selectSurface("CHAT");
        cherry.selectSurface("VOICE");
        test.check(!cherry.requestTranscript(insertion)&&!cherry.applyInput(insertion,"late"),
            "leave and return invalidates captured selection");
        cherry.selectSurface("CHAT");
        const ref={id:"opaque-fixture-reply"};
        cherry.committedReplyRef=ref;
        const replyCapture=cherry.captureInput(0,0);
        test.check(!cherry.request("SPEAK_REPLY",token,"CHAT")&&
            !cherry.requestReply(replyCapture,{id:"opaque-fixture-reply"}),"raw draft and copied ref refused");
        test.check(cherry.requestReply(replyCapture,ref)&&replies.length===1&&replies[0]===ref,
            "explicit opaque reply reference only");
        cherry.committedReplyRef=null;
        test.check(!cherry.requestReply(replyCapture,ref),"retired reply refused");
        cherry.selectSurface("VOICE");
        test.check(actions.length===2,"input operations never dispatch");
        cherry.selectSurface("CHAT");
        test.check(cherry.visibleAttachments.length===1&&cherry.visibleAttachments[0].label==="fixture.txt",
            "CHAT selection retained on surface switch");
        const observation=Object.freeze({id:"held-history"});
        let historyRequests=0;
        cherry.historyConversationRequested.connect((o,id,rev)=>{
            test.check(o===observation&&id==="history-fixture"&&rev===2,"exact history selection forwarded");
            historyRequests++;
        });
        cherry.selectSurface("HISTORY");
        test.check(cherry.historyPanel.visible&&cherry.historyPanel.matchingSessions.length===0,
            "actual HISTORY rail mounts default held");
        cherry.historyRecords=[{session_id:"history-fixture",tree_key:"CHERRY",title:"Fixture conversation",
            state:"OPEN",revision:2,created_at_ms:1,updated_at_ms:2}];
        cherry.verifyHistoryObservation=(o,k)=>o===observation&&k==="CHERRY";
        cherry.historyObservation=observation;cherry.historyObservationCurrent=true;
        test.check(cherry.historyPanel.matchingSessions.length===1&&
            cherry.historyPanel.requestOpen("history-fixture",2)&&historyRequests===1,
            "mounted history uses owner observation and exact session intent");
        test.check(!cherry.request("SEND",token,"HISTORY")&&actions.length===2,
            "history selection does not dispatch");
        cherry.selectSurface("CHAT");
        test.check(!cherry.historyPanel.visible&&cherry.historyRecords.length===0&&!cherry.historyObservation&&
            cherry.chatDraft==="prefix conversation draft","history retirement preserves original chat draft");
        cherry.selectSurface("HISTORY");
        test.check(cherry.historyPanel.matchingSessions.length===0&&!cherry.historyPanel.requestOpen("history-fixture",2),
            "reopen requires fresh history observation");
        cherry.selectSurface("CHAT");
        cherry.inputReady=false;cherry.viewLease=null;
        test.check(cherry.visibleAttachments.length===0,"lost lease clears unresolved selections");
        test.check(!cherry.request("SEND",token,"CHAT"),"held controls refuse");
        if(!test.failed)console.info("FOREST_CHERRY_SURFACE_PASS");
    }
    function verifyComposition() {
        const b={ownerId:"fixture-shared",sessionId:"fixture-session",treeKey:"cherry",revision:1,model:"fixture:local"};
        let sends=0,acks=0,stops=0,withdraws=0;
        const corr={token:"shared-control"};
        const host={
            observe:function(e){return true;},
            submit:function(m,d,e){sends++;return {accepted:true,correlation:corr};},
            attach:function(c){acks++;return c===corr;},
            stop:function(c){stops++;return c===corr;},
            withdraw:function(c){withdraws++;return c===corr;}
        };
        const o=SharedOwner.createOwner(host,b,function(v){return v===clientA||v===clientB;},function(v){return 4;});
        const c=o.client;
        clientA.ownerClient=c;clientB.ownerClient=c;
        clientA.subscription=c.subscribe(clientA);clientB.subscription=c.subscribe(clientB);
        test.check(clientA.subscription&&clientB.subscription&&!c.subscribe({}),"two verified presentation clients");
        clientA.inputLease=c.acquire(clientA.subscription);
        test.check(c.verifyLease(clientA.subscription,clientA.inputLease)&&
            !c.verifyLease(clientB.subscription,clientA.inputLease)&&
            c.verifyDraft(clientA.subscription,clientA.inputLease,4)&&
            !c.verifyDraft(clientA.subscription,clientA.inputLease,3),"independent exact lease/draft validation");
        test.check(o.start()&&!o.start(),"one original owner observe");
        test.check(!clientA.send("stale",3)&&!clientB.send("observer",4),"stale draft and observer refused");
        test.check(clientA.send("shared exact draft",4)&&sends===1&&acks===1,"one original SEND ACK");
        clientA.refresh();clientB.refresh();
        test.check(clientA.feed.messages.length===1&&clientB.feed.messages.length===1
            &&clientB.feed.messages[0].body==="shared exact draft","both actual feeds display original");
        const old=clientA.inputLease;
        clientB.inputLease=c.transfer(old,clientB.subscription);
        test.check(clientB.inputLease&&!clientA.stop()&&!c.verifyLease(clientA.subscription,old),"old lease STOP refused");
        test.check(clientA.detach()&&withdraws===0,"view detachment preserves operation");
        test.check(clientB.stop()&&stops===1,"current client original STOP");
        test.check(o.transport.receive(host,1,corr,{sequence:1,status:"UNKNOWN_HOLD",text:"",
            local_outcome:"ABORTED_LOCAL",provisional:false,native_admitted:false}),"original terminal");
        clientB.refresh();
        test.check(clientB.rendered.state.status==="UNKNOWN_HOLD"&&!clientB.rendered.canSubmit,
            "terminal shown without rearm");
        test.check(c.end(clientB.inputLease)&&withdraws===1,"explicit owner END");
        clientB.refresh();
        test.check(clientB.feed.messages.length===0,"retired recipient cleared");
        if(!test.failed)console.info("FOREST_SHARED_CLIENTS_PASS");
    }
    // Separate held owner witness; no second ForestW, no provider or audio.
    function verifySharedOwner() {
        const b={ownerId:"fixture-owner",sessionId:"fixture-session",treeKey:"cherry",revision:1,model:"fixture:local"};
        const guard=Lease.createViewLeaseGuard(b);
        const first=guard.subscribe({},b,true), second=guard.subscribe({},b,true);
        const lease=guard.acquireInput(first,b);
        const projection=Projection.createProjection();
        const owner=Request.createLocalRequestOwner();
        let submits=0, attaches=0, stops=0, withdrawals=0;
        const correlation={token:"held-control"};
        const host={
            observe:function(e){return true;},
            submit:function(model,prompt,e){submits++;return {accepted:true,correlation:correlation};},
            attach:function(c){attaches++;return c===correlation && projection.snapshot().rows.length===1;},
            stop:function(c){stops++;return c===correlation;},
            withdraw:function(c){withdrawals++;return true;}
        };
        test.check(first && second && lease && guard.permitsInput(lease,b),"QML guard initial identity");
        test.check(owner.observe(host,1,b.model,projection),"shared original observe");
        test.check(owner.submit(b.model,"held exact draft",1),"shared original attach");
        test.check(submits===1 && attaches===1,"shared original ACK once");
        const next=guard.transferInput(lease,second,b);
        test.check(next && !guard.permitsInput(lease,b) && guard.permitsInput(next,b),"QML exclusive transfer");
        test.check(guard.detach(first) && !guard.detach(first),"QML stale detach");
        test.check(withdrawals===0 && owner.state().canStop && !owner.state().canSubmit,"detach preserves original operation");
        const copy=projection.snapshot();
        test.check(copy.rows.length===1 && copy.rows[0].body==="held exact draft","shared exact draft projection");
        copy.rows[0].body="foreign";
        test.check(projection.snapshot().rows[0].body==="held exact draft","projection read copy");
        test.check(owner.stop() && stops===1,"original STOP after transfer");
        test.check(owner.receive(1,correlation,{sequence:1,status:"UNKNOWN_HOLD",text:"",
            local_outcome:"ABORTED_LOCAL",provisional:false,native_admitted:false}),"original held terminal");
        test.check(projection.snapshot().state.terminal && !owner.state().canSubmit,"no rearm from terminal");
        const b2=Object.assign({},b,{revision:2});
        // Pure guard compatibility only; this is not a commit or settlement grant.
        test.check(guard.advanceRevision(b,b2,[second]),"QML revision rebind");
        test.check(!guard.permitsInput(next,b2) && guard.permitsObservation(second,b2),"QML revision invalidates lease");
        owner.withdraw(); guard.close();
        test.check(withdrawals===1 && projection.snapshot().rows.length===0,"explicit owner withdrawal");
        if(!test.failed) console.info("FOREST_SHARED_OWNER_HELD_PASS");
    }
    Timer {
        interval: 250
        running: true
        repeat: true
        onTriggered: {
            const input = test.find(forest.contentItem,"forestPromptInput");
            const send = test.find(forest.contentItem,"forestSendButton");
            const loader = test.find(forest.contentItem,"forestPublicPreviewLoader");
            test.check(input && send && loader,"actual mounted composer");
            if (++test.ticks > 80) test.check(false,"bounded test deadline");
            if (test.failed) { stop(); Qt.quit(); return; }
            switch (test.phase) {
            case 0:
                test.verifySharedOwner();
                test.verifyComposition();
                test.verifyCherrySurface();
                test.beginCherryImport();
                test.check(!send.enabledAction && !forest.chatHostTrusted,"default held");
                forest.modelPopupOpen = true;
                test.phase++;
                break;
            case 1:
                if (!test.importDone)break;
                if (!forest.equipLocalModel("small","fixture:local")) break;
                forest.chooseModelForm("SMALL");
                forest.modelPopupOpen = false;
                test.check(forest.selectedLocalModel === "fixture:local","disposable inventory selected");
                forest.localRequestHost = heldHost;
                input.text = test.draft;
                test.phase++;
                break;
            case 2:
                if (!send.enabledAction) break;
                test.check(loader.item && test.find(loader.item,"forestRealLocalFeed"),
                    "same existing Loader mounts real feed");
                send.primaryRequested();
                test.check(heldHost.submits === 1 && input.text === test.draft
                    && forest.localRequestState.status === "HELD" && !send.enabledAction,
                    "held result preserves draft and locks retry");
                forest.localRequestHost = controlHost;
                test.phase++;
                break;
            case 3:
                if (!send.enabledAction) break;
                send.primaryRequested();
                test.check(input.text === test.draft && forest.localRequestState.status === "SUBMITTING","pending SEND retains exact draft");
                test.phase = 30;
                break;
            case 30:
                if (forest.localRequestState.status !== "ACCEPTED") break;
                test.check(controlHost.attaches === 1 && input.text === ""
                    && send.askLabel === "STOP" && !forest.chatHostTrusted,
                    "original acceptance attaches and changes composer action");
                const statusLabel = test.find(loader.item,"forestRealLocalStatus");
                test.check(statusLabel && statusLabel.text === "LOCAL // REQUEST ACCEPTED", "actual status label accepted");
                test.check(forest.receiveLocalSnapshot(controlHost.epoch,controlHost.correlation,
                    {sequence:1,status:"PREPARED",text:"",local_outcome:"UNKNOWN_HOLD",
                     provisional:false,native_admitted:false}),"prepared status only");
                test.check(statusLabel && statusLabel.text === "LOCAL // REQUEST PREPARED", "actual prepared label");
                send.primaryRequested();
                test.check(controlHost.stops === 1 && !send.enabledAction
                    && forest.localRequestState.status === "STOP_REQUESTED","original STOP invoked");
                test.check(statusLabel && statusLabel.text === "LOCAL // STOP REQUESTED // OUTCOME PENDING", "actual pending STOP label");
                test.check(!forest.receiveLocalSnapshot(controlHost.epoch,{},{}),"foreign correlation refused");
                test.check(forest.receiveLocalSnapshot(controlHost.epoch,controlHost.correlation,
                    {sequence:2,status:"UNKNOWN_HOLD",text:"",local_outcome:"ABORTED_LOCAL",
                     provisional:false,native_admitted:false}),"original terminal accepted");
                test.check(statusLabel && statusLabel.text === "LOCAL // LOCAL TURN ABORTED // PROVIDER STATE UNKNOWN", "actual local abort label");
                controlHost.ready = false;
                test.phase = 31;
                break;
            case 31:
                const retained = test.find(loader.item,"forestRealLocalFeed");
                const retainedStatus = test.find(loader.item,"forestRealLocalStatus");
                test.check(loader.active && retained && retained.messages.length === 1
                    && retained.messages[0].body === test.draft && retainedStatus
                    && retainedStatus.text === "LOCAL // LOCAL TURN ABORTED // PROVIDER STATE UNKNOWN",
                    "transport readiness loss preserves terminal view");
                test.check(!send.enabledAction && controlHost.withdrawals === 0,
                    "transport readiness loss does not rearm or withdraw");
                controlHost.ready = true;
                test.phase = 32;
                break;
            case 32:
                test.check(loader.active && !send.enabledAction && controlHost.withdrawals === 0,
                    "readiness recovery cannot rearm used original");
                forest.menuOpen = false;
                test.phase = 4;
                break;
            case 4:
                test.check(!loader.active && !send.enabledAction && controlHost.withdrawals === 1,
                    "close withdraws original and removes feed");
                if (!test.failed) console.info("FOREST_REAL_LOCAL_MOUNT_PASS");
                forest.localRequestHost = null;
                forest.menuOpen = true;
                forest.modelPopupOpen = true;
                test.phase = 39;
                break;
            case 39:
                if (!forest.equipLocalModel("small",test.actualModel)) break;
                forest.chooseModelForm("SMALL");
                forest.modelPopupOpen = false;
                test.check(forest.selectedLocalModel === test.actualModel,"actual public model selected");
                forest.localRequestHost = actualHost;
                input.text = test.actualDraft;
                test.check(actualHost.start(),"explicit actual held child start");
                test.phase = 40;
                break;
            case 40:
                if (!send.enabledAction) break;
                test.check(actualHost.ready && forest.localRequestState.status === "READY",
                    "actual child observed through existing Forest composer");
                send.primaryRequested();
                test.check(input.text === test.actualDraft && forest.localRequestState.status === "SUBMITTING",
                    "actual child pending SEND retains draft");
                test.phase = 41;
                break;
            case 41:
                if (!actualHost.reaped) break;
                test.check(actualHost.outcome === "CLOSED" && !actualHost.ready,
                    "actual process exit: " + actualHost.outcome + " ready=" + actualHost.ready);
                test.check(forest.localRequestState.status === "HELD",
                    "actual owner status: " + forest.localRequestState.status);
                test.check(input.text === test.actualDraft,"actual original draft retained");
                test.check(!send.enabledAction && !forest.chatHostTrusted,
                    "actual controls held: send=" + send.enabledAction + " trust=" + forest.chatHostTrusted);
                test.check(loader.active,"actual display retained");
                test.check(!actualHost.start(),"actual child cannot restart");
                if (!test.failed) console.info("FOREST_REAL_RUNTIME_MOUNT_PASS");
                forest.menuOpen = false;
                test.check(cherryHost.start(),"explicit second actual held process start");
                test.phase=42;
                break;
            case 42:
                if(!cherryHost.ready)break;
                const identity=cherryHost.runtimeIdentity;
                test.check(identity&&identity.admission==="HOLD"&&identity.sessionId===null,
                    "no native session admission");
                const b={ownerId:identity.ownerId,sessionId:"held-cherry-only",treeKey:"cherry",revision:0,model:test.actualModel};
                const owner=SharedOwner.createOwner(cherryHost,b,v=>v===cherry,v=>v.chatRevision);
                test.cherryRuntimeOwner=owner;
                cherry.selectSurface("CHAT");
                cherry.edit(test.actualDraft);
                test.cherryRuntimeSub=owner.client.subscribe(cherry);
                const lease=owner.client.acquire(test.cherryRuntimeSub);
                test.check(!!lease,"actual Cherry recipient lease");
                cherry.conversationClient.ownerClient=owner.client;
                cherry.conversationClient.subscription=test.cherryRuntimeSub;
                cherry.conversationClient.inputLease=lease;
                cherry.viewLease=lease;cherry.inputReady=true;
                cherry.allowedActions=["SEND","STOP_REPLY"];
                test.check(owner.start(),"actual Cherry shared owner observe");
                test.phase=43;
                break;
            case 43:
                if(!cherry.conversationClient.rendered||!cherry.conversationClient.rendered.canSubmit)break;
                const capture=cherry.captureInput(0,0);
                cherry.request("SEND",cherry.viewLease,"CHAT",capture);
                test.check(cherry.conversationClient.rendered.state.status==="SUBMITTING"
                    &&cherry.chatDraft===test.actualDraft&&!cherry.conversationClient.rendered.canSubmit,
                    "actual Cherry SEND crosses original Runtime process, draft retained");
                test.check(!cherry.request("SEND",cherry.viewLease,"CHAT",capture),"no duplicate pending SEND");
                test.phase=44;
                break;
            case 44:
                if(!cherryHost.reaped)break;
                test.check(cherryHost.outcome==="CLOSED"&&cherry.conversationClient.rendered.state.status==="HELD"
                    &&cherry.conversationClient.feed.messages.length===0&&cherry.chatDraft===test.actualDraft,
                    "actual Cherry held result displayed without fabricated output");
                test.check(!cherry.request("SEND",cherry.viewLease,"CHAT",cherry.captureInput(0,0))
                    &&!cherry.request("STOP_REPLY",cherry.viewLease,"CHAT",cherry.captureInput(0,0)),
                    "retired original cannot send or stop");
                test.check(test.cherryRuntimeOwner.client.detach(test.cherryRuntimeSub),"release original held subscription");
                cherry.inputReady=false;cherry.viewLease=null;cherry.allowedActions=[];
                cherry.conversationClient.inputLease=null;cherry.conversationClient.subscription=null;
                cherry.conversationClient.ownerClient=null;
                if(!test.failed)console.info("FOREST_CHERRY_REAL_RUNTIME_ROUTE_PASS");
                stop();Qt.quit();
                break;
            }
            if (test.failed) { stop(); Qt.quit(); }
        }
    }
}
