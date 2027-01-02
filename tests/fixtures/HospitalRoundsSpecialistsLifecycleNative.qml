import QtQuick
import QtQuick.Window
import QtTest
import Quickshell
import "services/hospital" as Hospital
import "widgets" as Views
ShellRoot {
    QtObject{id:floor
        property int floorCount:3
        function floorAt(i){return {floorId:"fixture"+i,label:"Fixture"+i,origin:i===2?"":("https://github.com/fixture/floor"+i),bedCount:0};}
    }
    Hospital.HospitalRoundsService{id:rounds;floorService:floor}
    Hospital.HospitalSpecialistRegistryService{id:registry}
    Window{id:w;width:650;height:520;visible:true
        property int step:0
        property int stage:0
        property int ticks:0
        property bool measured:false
        readonly property var owner:step<2?rounds:registry
        Views.HospitalRoundsView{id:roundView;anchors.fill:parent;roundsService:rounds;visible:w.step<2}
        Views.HospitalSpecialistsView{id:specialistView;anchors.fill:parent;registryService:registry;visible:w.step>=2}
        TestEvent{id:pointer}
        function find(p,name,seen=[]){if(!p||seen.includes(p))return null;seen.push(p);if(p.objectName===name)return p;for(const c of p.children??[]){const hit=find(c,name,seen);if(hit)return hit;}return null;}
        function check(v,msg){if(!v)throw Error(msg)}
        Timer{interval:100;repeat:true;running:true
            onTriggered:try{
                if(++w.ticks>130)throw Error("timeout "+w.step+" "+w.stage);
                if(w.stage===0){
                    if(!registry.loaded)return;
                    const b=w.step<2?w.find(roundView,"hospitalRoundsRefresh"):w.find(specialistView,"hospitalSpecialistsRefresh");
                    w.check(b&&pointer.mouseClick(b,b.width/2,b.height/2,Qt.LeftButton,Qt.NoModifier,0),"actual pointer");
                    w.check(w.owner.refreshLifecycle.phase==="running","admitted read");
                    w.measured=false;w.stage=1;return;
                }
                if(w.owner.refreshLifecycle.busy){if(w.owner.refreshLifecycle.progress>0&&w.owner.refreshLifecycle.progress<1)w.measured=true;return;}
                const expected=w.step===0||w.step===2?"failure":"success";
                w.check(w.owner.refreshLifecycle.phase===expected,"terminal "+w.step+" "+w.owner.refreshLifecycle.phase+" "+w.owner.lastError);
                if(w.step<2)w.check(w.measured&&rounds.floors.length===3&&rounds.verifiedFloors===(w.step===0?2:3),"actual measured floor receipts");
                const b=w.step<2?w.find(roundView,"hospitalRoundsRefresh"):w.find(specialistView,"hospitalSpecialistsRefresh");
                const art=w.find(b,"repeatLoadingOuroborosArtwork");
                w.check(art&&art.phase===expected&&art.filledTailCount===(w.step===0?4:w.step===2?0:6),"exact actual glyph");
                if(++w.step===4){console.info("HOSPITAL_ROUNDS_SPECIALIST_LIFECYCLE_PASS");Qt.exit(0);return;}w.stage=0;
            }catch(e){console.error("HOSPITAL_ROUNDS_SPECIALIST_LIFECYCLE_FAIL",String(e),e.stack);Qt.exit(1);}
        }
    }
}
