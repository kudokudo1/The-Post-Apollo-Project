import QtQuick
import Quickshell
import "./widgets/forest/ui2/SharedConversationOwner.js" as SharedOwner

ShellRoot {
    id: root
    property var owner: null
    property var view: ({})
    property var sub: null
    property var lease: null
    property bool complete: false
    property bool failed: false
    function fail(reason) {
        if(failed)return;
        failed=true;
        console.error("CHERRY_DEV_IPC_FAIL "+reason);
        Qt.quit();
    }
    ForestRuntimeProcess {
        id: host
        privateDirectory: Quickshell.shellPath("private")
        onReadyChanged: {
            if(!ready)return;
            if(runtimeIdentity.admission!=="DEVELOPMENT_LOCAL"){root.fail("identity");return;}
            const b={ownerId:runtimeIdentity.ownerId,sessionId:"dev-test",
                treeKey:"CHERRY",revision:0,model:"Cherry:Tree"};
            root.owner=SharedOwner.createOwner(host,b,
                function(v){return v===root.view;},function(v){return 0;},true);
            const c=root.owner.client;
            root.sub=c.subscribe(root.view);
            root.lease=c.acquire(root.sub);
            if(!root.lease||!root.owner.start())root.fail("start owner");
        }
        onObserved: function(e,r) {
            if(!root.owner.transport.observed(host,e,r)
                ||!root.owner.client.read(root.sub,root.lease).canSubmit){
                root.fail("observe");return;
            }
            root.owner.client.submit(root.lease,e===1?"Reply with READY.":"What did you just say?",0);
            if(root.owner.client.read(root.sub,root.lease).state.status!=="SUBMITTING")root.fail("send");
        }
        onSubmissionFinished: function(e,r) {
            if(!r||r.accepted!==true){root.fail("submit "+r);return;}
            root.owner.transport.submissionFinished(host,e,r);
        }
        onAttachmentFinished: function(e,c,r) {
            if(!root.owner.transport.attachmentFinished(host,e,c,r))root.fail("attachment");
        }
        onSnapshotReceived: function(e,c,s) {
            if(!root.owner.transport.receive(host,e,c,s)){
                root.fail("receive "+s.status);return;
            }
            const result=root.owner.client.read(root.sub,root.lease);
            if(s.status==="DEVELOPMENT_FAILED"){root.fail(s.reason);return;}
            if(s.status==="DEVELOPMENT_COMPLETE"){
                if(result.rows.length!==(e===1?2:4)||result.rows[0].body!=="Reply with READY."
                    ||result.rows[1].body!=="READY"||result.state.status!=="DEVELOPMENT_COMPLETE"
                    ||result.canSubmit||result.canStop){root.fail("display");return;}
                if(e===2){
                    if(result.rows[2].body!=="What did you just say?"||result.rows[3].body!=="I said READY."){root.fail("follow-up display");return;}
                    root.complete=true;
                }
            }
        }
        onFault: root.fail("runtime fault")
        onFinished: {
            if(!root.complete||!reaped||outcome!=="CLOSED"){root.fail("retirement");return;}
            console.info("CHERRY_DEV_IPC_PASS real process, shared owner and B2 loopback response");
            Qt.quit();
        }
    }
    Timer { interval:15000; running:true; onTriggered:root.fail("deadline") }
    Component.onCompleted: Qt.callLater(function(){if(!host.start(1,true))root.fail("start");})
}
