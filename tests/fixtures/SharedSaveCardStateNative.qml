import QtQuick
import QtTest
import Quickshell
import qs.components as C
ShellRoot{
    id:h
    property int step:0
    property int ticks:0
    property int clicks:0
    property bool capturing:false
    property var ref:({id:"fictional",domain:"authoring-form",version:1,revision:2,sha256:"a".repeat(64)})
    property var entries:[{ref:ref}]
    QtObject{id:owner;property bool busy:false;property string notice:""}
    TestEvent{id:pointer}
    FloatingWindow{
        id:w;visible:true;implicitWidth:240;implicitHeight:80
        Rectangle{
            id:scene;anchors.fill:parent;color:"#20102b"
            C.SaveButton{id:momentary;x:10;y:10;width:43;height:28;onSaveRequested:h.clicks++}
            C.SaveButton{id:verified;x:65;y:10;width:43;height:28;saved:verifiedArchive(owner,h.ref,h.entries,true);available:!owner.busy;onSaveRequested:h.clicks++}
            C.SaveButton{id:locked;x:120;y:10;width:43;height:28;saved:true;available:false;enabled:false;onSaveRequested:h.clicks++}
        }
    }
    function fail(s){console.error("SHARED_SAVE_STATE_FAIL",step,s);Qt.exit(1)}
    function checkBase(){return !momentary.saved&&momentary.cardRotation===0&&momentary.activeBorderColor===C.Colors.blue&&verified.saved&&verified.cardRotation===180&&verified.fillColor===C.Colors.yellow&&locked.saved&&locked.opacity===1&&locked.fillColor===C.Colors.yellow;}
    function capture(name,next){capturing=true;if(!scene.grabToImage(img=>{if(!img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png")){h.fail("capture");return;}h.capturing=false;h.step=next;})){h.fail("capture unavailable");}}
    Timer{interval:250;repeat:true;running:true;onTriggered:{
        if(h.capturing)return;if(++h.ticks>45){h.fail("timeout");return;}
        if(h.step===0){if(h.ticks<4)return;if(!h.checkBase()){h.fail("default blue upright and actual verified yellow saved");return;}h.capture("shared-save-states",1);return;}
        if(h.step===1){owner.busy=true;h.step++;return;}
        if(h.step===2){if(verified.saved||verified.cardRotation!==0){h.fail("pending not saved");return;}owner.busy=false;owner.notice="OUTCOME UNKNOWN // REFRESH";h.step++;return;}
        if(h.step===3){if(verified.saved||verified.cardRotation!==0){h.fail("failed not saved");return;}owner.notice="SAVED // Fictional R2";h.entries=[{ref:Object.assign({},h.ref,{revision:3})}];h.step++;return;}
        if(h.step===4){if(verified.saved||verified.cardRotation!==0){h.fail("mismatched durable revision");return;}h.entries=[{ref:h.ref}];h.step++;return;}
        if(h.step===5){if(!h.checkBase()||!pointer.mouseClick(momentary,momentary.width/2,momentary.height/2,Qt.LeftButton,Qt.NoModifier,0)||h.clicks!==1||momentary.saved){h.fail("momentary click never self marks saved");return;}console.info("SHARED_SAVE_STATE_PASS");Qt.quit();}
    }}
}
