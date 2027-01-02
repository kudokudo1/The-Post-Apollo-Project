import QtQuick
import QtQuick.Window
import QtTest
import Quickshell
import "services/hospital" as Hospital
import "components" as PA
ShellRoot {
    Hospital.HospitalRoomLifecycleService{id:owner;active:true;roomId:"fixture-review"}
    Window{id:w;width:350;height:100;visible:true
        property int step:0
        property int phase:0
        property int ticks:0
        PA.HospitalActionButton{id:key;anchors.centerIn:parent;width:160;height:30
            label:owner.loading?"READING PX ROOM":"REFRESH ROOM LIFECYCLE";compactIcon:"↻"
            repeatLifecycle:owner.refreshLifecycle;enabledAction:!owner.loading&&!owner.operating
            onTriggered:owner.refresh()
        }
        TestEvent{id:pointer}
        function check(v,msg){if(!v)throw Error(msg)}
        Timer{interval:120;repeat:true;running:true
            onTriggered:try{
                if(++w.ticks>110)throw Error("timeout");
                if(w.phase===0){
                    w.check(!owner.permissionReady,"negative native probe remains denied");
                    w.check(pointer.mouseClick(key,key.width/2,key.height/2,Qt.LeftButton,Qt.NoModifier,0),"actual button pointer");
                    w.check(owner.loading&&owner.refreshLifecycle.phase==="running"&&!owner.reviewReady,"real admitted protected read");
                    w.check(!owner.refresh(),"duplicate refused");w.phase=1;return;
                }
                if(owner.loading)return;
                const expect=w.step===0||w.step===1?"failure":"success";
                w.check(owner.refreshLifecycle.phase===expect&&owner.reviewReady===(expect==="success"),"exact terminal review "+owner.lastError);
                w.check(!owner.permissionReady&&!owner.operating&&!owner.unresolvedOutcome,"read cannot grant write authority");
                if(++w.step===3){console.info("HOSPITAL_ROOM_REVIEW_RELOAD_NATIVE_PASS");Qt.exit(0);return;}w.phase=0;
            }catch(e){console.error("HOSPITAL_ROOM_REVIEW_RELOAD_NATIVE_FAIL",String(e),e.stack);Qt.exit(1);}
        }
    }
}
