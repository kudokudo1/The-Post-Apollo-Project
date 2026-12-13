import QtQuick
import QtQuick.Window
import Quickshell
import "widgets/forest/ui2" as UI
import "widgets" as Forest
ShellRoot {
    id:root
    property bool failed:false
    property int requests:0
    property var ticket:Object.freeze({id:"held-observation"})
    // Nested test hook deliberately does not trigger a QML binding change.
    property var verificationHook:({run:null})
    function verify(o,t){
        const action=verificationHook.run;
        if(action){verificationHook.run=null;action();}
        return o===ticket&&t==="CHERRY";
    }
    function check(ok,reason){if(!ok){failed=true;console.error("CHERRY_HISTORY_FAIL "+reason);}}
    function row(id,tree,title,state,rev,updated){
        return {session_id:id,tree_key:tree,title:title,state:state,revision:rev,created_at_ms:1,updated_at_ms:updated};
    }
    Window {
        width:480;height:340;visible:true
        UI.CherryHistoryPanel {
            id:history
            anchors.fill:parent
            treeKey:"CHERRY"
            verifyObservation:(o,t)=>root.verify(o,t)
            onConversationRequested:(o,id,rev)=>{
                root.check(o===root.ticket&&id==="a"&&rev===2,"exact history intent");
                root.requests++;
            }
        }
    }
    Window {
        width:180;height:340;visible:true
        Forest.ForestChatList {
            id:defaultRail
            anchors.fill:parent
            treeKey:"CHERRY"
            hostConnected:true
            sessions:history.records
            onSessionRequested:(id,rev)=>root.check(false,"default Forest must not emit selection")
        }
    }
    Timer {
        interval:200;running:true;repeat:false
        onTriggered:{
            history.records=[root.row("a","CHERRY","First conversation","OPEN",2,2),
                root.row("b","CHERRY","Other conversation","OPEN",4,3),
                root.row("c","MAPLE","Foreign conversation","OPEN",2,4),
                root.row("d","CHERRY","Archived conversation","ARCHIVED",1,5)];
            root.check(history.matchingSessions.length===0&&!history.requestOpen("a",2),"default held");
            root.check(defaultRail.matchingSessions.length===2&&defaultRail.matchingSessions===defaultRail.visibleSessions&&
                !defaultRail.requestSession("a",2),"default Forest unfiltered and read-only");
            history.observation=root.ticket;history.observationCurrent=true;
            root.check(history.matchingSessions.length===2&&history.matchingSessions[0].session_id==="b","existing Forest scope and ordering");
            history.searchText="FIRST";
            root.check(history.matchingSessions.length===1&&!history.requestOpen("b",4),"search exact matching view");
            root.check(!history.requestOpen("a",1)&&history.requestOpen("a",2)&&root.requests===1,"current exact revision only");
            const priorRecords=history.records;
            root.verificationHook.run=()=>{history.records=priorRecords.slice();};
            root.check(!history.requestOpen("a",2)&&root.requests===1,"record replacement during verification refused");
            root.verificationHook.run=()=>{history.observationCurrent=false;};
            root.check(!history.requestOpen("a",2)&&root.requests===1,"reentrant revocation refused");
            root.check(history.matchingSessions.length===0&&!history.requestOpen("a",2),"revoked observation");
            history.observationCurrent=true;
            root.verificationHook.run=()=>{history.observation={id:"replacement"};};
            root.check(!history.requestOpen("a",2)&&root.requests===1,"reentrant observation replacement refused");
            history.observation=root.ticket;history.observationCurrent=true;
            history.treeKey="MAPLE";
            root.check(!history.current()&&history.matchingSessions.length===0&&!history.requestOpen("c",2),"foreign tree refused");
            history.treeKey="CHERRY";
            history.observationCurrent=false;
            history.observation={id:"held-observation"};history.observationCurrent=true;
            root.check(history.matchingSessions.length===0,"copied observation refused");
            if(!root.failed)console.info("CHERRY_HISTORY_PASS");
            Qt.quit();
        }
    }
}
