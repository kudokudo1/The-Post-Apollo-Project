import QtQuick
import QtQuick.Window
import QtTest
import Quickshell
import Quickshell.Io
import "components" as PA
import "services/hospital" as Hospital
import "widgets" as Views
ShellRoot {
    Hospital.HospitalDoctorService{id:doctor}
    Hospital.HospitalProviderService{id:provider}
    Hospital.HospitalResponsibilityService{id:graph}
    function registryRoutes(includeProvider) {
        const routes=[
            {life:graph.readLifecycle,invoke:function(){return graph.refreshDurableGraph();}},
            {life:doctor.readLifecycle,invoke:function(){if(!doctor.refreshing)return doctor.refresh();return false;}}
        ];
        if(includeProvider)routes.push({life:provider.readLifecycle,invoke:function(){if(!provider.refreshing)return provider.refresh();return false;}});
        return routes;
    }
    Window{id:w;width:1060;height:800;visible:true
        property int tab:0
        property int stage:0
        property int ticks:0
        property int testRound:0
        property bool measured:false
        FileView{id:manualMarker;path:Quickshell.env("HOME")+"/manual-stage";blockWrites:true}
        PA.RepeatOperationLifecycle{id:staleOwner}
        Hospital.HospitalReadAggregate{id:staleAggregate;currentScope:"scope-a"}
        function mark(value){manualMarker.setText(value);}
        function staleProof(){
            const route={life:staleOwner,invoke:function(){return staleOwner.begin("a");}};
            w.check(staleAggregate.invoke([route])&&staleAggregate.busy,"stale route admitted");
            staleOwner.advance(staleOwner.ticket,.5);
            w.check(staleAggregate.lifecycle.progress===.5,"honest inner measured progress");
            staleAggregate.currentScope="scope-b";
            staleOwner.complete(staleOwner.ticket,"success");
            w.check(staleAggregate.lifecycle.phase==="cancelled","late original cannot settle changed scope");
        }
        readonly property var room:({roomId:"room-fixture",sessionId:"session-fixture",hasActiveSession:true,name:"Fixture"})
        // The header's automatic initial refresh is the existing behavior;
        // wait until its receipts drain before the actual manual pointer.
        Views.HospitalRegisteredWorkerView{id:worker;anchors.fill:parent
            active:w.tab===0;visible:active;initialMode:"chat"
            pinnedRoomId:"room-fixture";pinnedSessionId:"session-fixture";roomData:w.room
            registryReloadRoutes:registryRoutes(true)
            allRooms:graph.durableRooms;allSessions:graph.durableSessions
            availableDoctors:doctor.doctors;availableProviders:provider.providers
            onRefreshRequested:{for(const route of registryRoutes(true))route.invoke();}
        }
        Views.HospitalRoomContinuityView{id:continuity;anchors.fill:parent
            active:w.tab===1||w.tab===2;visible:active;roomId:"room-fixture";roomData:w.room
            registryReloadRoutes:registryRoutes(true)
        }
        Flickable{id:staffViewport;anchors.fill:parent;visible:w.tab===3;contentHeight:staff.height;clip:true
            Views.HospitalWorkforceManagerView{id:staff;width:staffViewport.width
                active:w.tab===3;mode:"STAFFING";selectedRoomId:"room-fixture"
                doctorService:doctor;providerService:provider;registryReloadRoutes:registryRoutes(false)
                rooms:graph.durableRooms;sessions:graph.durableSessions
                registryBusy:graph.graphLoading||doctor.refreshing
                roomsLoaded:graph.roomsLoaded;sessionsLoaded:graph.sessionsLoaded
            }
        }
        TestEvent{id:pointer}
        function find(p,name,seen=[]){if(!p||seen.includes(p))return null;seen.push(p);if(p.objectName===name)return p;for(const c of p.children??[]){const hit=find(c,name,seen);if(hit)return hit;}return null;}
        function check(v,msg){if(!v)throw Error(msg)}
        function key(){return w.tab===0?w.find(worker,"hospitalWorkerReload"):w.tab===1?w.find(continuity,"hospitalContinuityReload"):w.tab===2?w.find(continuity,"hospitalSuccessorReload"):w.find(staff,"hospitalStaffingReload");}
        Timer{interval:140;repeat:true;running:true
            onTriggered:try{
                if(++w.ticks>220)throw Error("timeout "+w.tab+" "+w.stage);
                if(w.tab===2&&!continuity.recoveryOpen)continuity.recoveryOpen=true;
                const b=w.key();if(!b)return;
                const art=w.find(b,"repeatLoadingOuroborosArtwork");
                if(!art)return;
                if(w.stage===0){
                    if(graph.graphLoading||doctor.refreshing||provider.refreshing||b.repeatLifecycle.busy||!b.enabledAction)return;
                    if(w.tab===3){const p=b.mapToItem(staffViewport.contentItem,0,0);staffViewport.contentY=Math.max(0,p.y-staffViewport.height/2);}
                    w.stage=1;return;
                }
                if(w.stage===1){
                    if(graph.graphLoading||doctor.refreshing||provider.refreshing||b.repeatLifecycle.busy||!b.enabledAction)return;
                    w.mark(String(w.tab)+"-"+(w.testRound===0?"fail":"ok"));
                    w.check(pointer.mouseClick(b,b.width/2,b.height/2,Qt.LeftButton,Qt.NoModifier,0),"actual pointer "+w.tab);
                    w.check(b.repeatLifecycle.busy&&art.phase==="running","actual admitted aggregate "+w.tab);
                    w.measured=false;w.stage=2;return;
                }
                if(b.repeatLifecycle.busy){if(b.repeatLifecycle.progress>0&&b.repeatLifecycle.progress<1)w.measured=true;return;}
                const expect=w.testRound===0?"failure":"success";
                w.check(b.repeatLifecycle.phase===expect&&w.measured&&
                    (expect==="failure"?art.filledTailCount>0&&art.filledTailCount<6:art.filledTailCount===6),
                    "verified aggregate "+w.tab+" phase "+b.repeatLifecycle.phase+" progress "+b.repeatLifecycle.progress);
                if(w.tab===0&&w.testRound===0)w.check(!worker.runtimeStatusVerified,"foreign status cannot authorize runtime");
                w.mark("");
                if(w.testRound===0){w.testRound=1;w.stage=0;return;}
                w.testRound=0;
                if(++w.tab===4){w.staleProof();console.info("HOSPITAL_MIXED_RELOAD_NATIVE_PASS");Qt.exit(0);return;}
                w.stage=0;
            }catch(e){console.error("HOSPITAL_MIXED_RELOAD_NATIVE_FAIL",String(e),e.stack);Qt.exit(1);}
        }
    }
}
