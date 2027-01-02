import QtQuick
import QtQuick.Window
import QtTest
import Quickshell
import "services/hospital" as Hospital
import "widgets" as Views
ShellRoot {
    Hospital.HospitalChartService{id:owner}
    Window{id:w;width:650;height:520;visible:true
        property int step:0
        property int stage:0
        property int ticks:0
        property bool measured:false
        readonly property var life:step===1||step===2?owner.suggestionsLifecycle:owner.allLifecycle
        Views.HospitalChartsView{id:chart;anchors.fill:parent;chartService:owner;visible:w.step===0||w.step===3}
        Views.HospitalChartSuggestionsView{id:suggestion;anchors.fill:parent;chartService:owner;visible:!chart.visible}
        TestEvent{id:pointer}
        function find(p,name,seen=[]){if(!p||seen.includes(p))return null;seen.push(p);if(p.objectName===name)return p;for(const c of p.children??[]){const hit=find(c,name,seen);if(hit)return hit;}return null;}
        function check(v,msg){if(!v)throw Error(msg)}
        Timer{interval:100;repeat:true;running:true
            onTriggered:try{
                if(++w.ticks>170)throw Error("timeout "+w.step+" "+w.stage);
                if(w.stage===0){owner.patientId="patient-fixture";owner.roomId="room-fixture";w.stage=1;return;}
                if(w.stage===1){if(owner.loading)return;w.stage=2;return;}
                if(w.stage===2){
                    const b=chart.visible?w.find(chart,"chartAllRefresh"):w.find(suggestion,"chartSuggestionsRefresh");
                    w.check(b&&pointer.mouseClick(b,b.width/2,b.height/2,Qt.LeftButton,Qt.NoModifier,0),"actual pointer");
                    w.check(w.life.phase==="running"&&w.life.progress===0,"admitted expected count");
                    w.measured=false;w.stage=3;return;
                }
                if(w.life.phase==="running"){if(w.life.progress>0&&w.life.progress<1)w.measured=true;return;}
                const expect=w.step<2?"failure":"success";
                w.check(w.life.phase===expect&&w.measured,"exact measured aggregate "+w.step+" "+w.life.phase+" "+owner.lastError);
                const b=chart.visible?w.find(chart,"chartAllRefresh"):w.find(suggestion,"chartSuggestionsRefresh");
                const art=w.find(b,"repeatLoadingOuroborosArtwork");
                w.check(art&&art.phase===expect&&art.filledTailCount===(w.step===0?4:w.step===1?3:6),"same terminal glyph");
                if(++w.step===4){console.info("HOSPITAL_CHART_READ_LIFECYCLE_PASS");Qt.exit(0);return;}
                w.stage=2;
            }catch(e){console.error("HOSPITAL_CHART_READ_LIFECYCLE_FAIL",String(e),e.stack);Qt.exit(1);}
        }
    }
}
