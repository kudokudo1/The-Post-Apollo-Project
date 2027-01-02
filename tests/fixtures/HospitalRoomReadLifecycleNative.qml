import QtQuick
import QtQuick.Window
import QtTest
import Quickshell
import "services/hospital" as Hospital
import "widgets" as Views
ShellRoot {
    Hospital.HospitalAssignmentService{id:orders}
    Hospital.HospitalRoomReportService{id:reports}
    Window {
        id:w;width:600;height:550;visible:true
        property int step:0
        property int stage:0
        property int ticks:0
        readonly property var owner:step%2===0?orders:reports
        QtObject{id:runtime;property string sessionId:"";property bool feedbackRunning:false;property bool operating:false}
        Views.HospitalAssignmentsView{id:orderView;anchors.fill:parent;visible:w.owner===orders;assignmentService:orders}
        Views.HospitalRoomReportsView{id:reportView;anchors.fill:parent;visible:w.owner===reports;reportService:reports;runtimeService:runtime}
        TestEvent{id:pointer}
        function find(p,name,seen=[]){if(!p||seen.includes(p))return null;seen.push(p);if(p.objectName===name)return p;for(const c of p.children??[]){const hit=find(c,name,seen);if(hit)return hit;}return null;}
        function check(v,msg){if(!v)throw Error(msg)}
        Timer{interval:120;repeat:true;running:true
            onTriggered:try{
                if(++w.ticks>150)throw Error("timeout "+w.step+" "+w.stage);
                if(w.stage===0){orders.roomId="fixture";reports.roomId="fixture";w.stage=1;return;}
                if(w.stage===1){
                    if(orders.loading||reports.loading||orders.refreshLifecycle.phase!=="success"||reports.refreshLifecycle.phase!=="success")return;
                    w.stage=2;return;
                }
                if(w.stage===2){
                    const btn=w.owner===orders?w.find(orderView,"assignmentServiceRefresh"):w.find(reportView,"reportServiceRefresh");
                    w.check(btn&&pointer.mouseClick(btn,btn.width/2,btn.height/2,Qt.LeftButton,Qt.NoModifier,0),"actual pointer");
                    w.check(w.owner.loading&&w.owner.refreshLifecycle.phase==="running","actual admitted room reader");
                    w.check(!w.owner.refresh(),"duplicate refused");
                    w.stage=3;return;
                }
                if(w.owner.loading)return;
                const expected=w.step<2?"failure":"success";
                w.check(w.owner.refreshLifecycle.phase===expected,"exact outcome "+w.step+" "+w.owner.refreshLifecycle.phase+" "+w.owner.lastError);
                const btn=w.owner===orders?w.find(orderView,"assignmentServiceRefresh"):w.find(reportView,"reportServiceRefresh");
                const glyph=w.find(btn,"repeatLoadingOuroborosArtwork");
                w.check(glyph&&glyph.phase===expected,"actual cap retained exact receipt");
                if(++w.step===4){console.info("HOSPITAL_ROOM_READ_LIFECYCLE_PASS");Qt.exit(0);return;}
                w.stage=2;
            }catch(e){console.error("HOSPITAL_ROOM_READ_LIFECYCLE_FAIL",String(e),e.stack);Qt.exit(1);}
        }
    }
}
