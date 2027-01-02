import QtQuick
import QtQuick.Window
import QtTest
import Quickshell
import qs.components as C
import "widgets/messanger" as S
ShellRoot {
 Window {
    id:root; width:460;height:150;visible:true
    property int readbacks:0
    property int restorations:0
    property int phase:0
    TestEvent{id:pointer}
    C.HospitalActionButton {
        id:hospital; x:10;y:10;width:120;height:29;label:"REFRESH";compactIcon:"↻"
        onTriggered:root.readbacks++
    }
    S.IdentityCenterLocalActionButton {
        id:local; x:140;y:10;width:150;height:29;label:"RELOAD DIRECTORY";role:"refresh"
        onTriggered:root.readbacks++
    }
    S.IdentityCenterLocalActionButton {
        id:restore; x:300;y:10;width:130;height:29;label:"RESTORE";role:"refresh"
        onTriggered:root.restorations++
    }
    function named(item,name){if(item.objectName===name)return item;for(const child of item.children??[]){const found=named(child,name);if(found)return found}return null}
    function click(item){return pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function need(value,reason){if(!value)throw Error(reason)}
    Timer {
        interval:250;repeat:true;running:true
        onTriggered:{
            try{
                if(root.phase===0) {
                    root.need(root.named(hospital,"resetOuroborosArtwork")&&root.named(local,"resetOuroborosArtwork"),"actual shared C10 art");
                    root.need(!root.named(restore,"resetOuroborosArtwork"),"restoration has no snake");
                    root.need(root.click(hospital)&&root.click(local)&&root.readbacks===2,"actual pointer repeat");
                    hospital.enabledAction=false;hospital.label="READING";
                } else if(root.phase===1) {
                    root.need(!root.named(hospital,"resetOuroborosArtwork"),"busy text restored");
                    root.click(hospital);root.need(root.readbacks===2,"busy click blocked");
                    hospital.label="REFRESH";hospital.enabledAction=true;
                } else {
                    root.need(root.named(hospital,"resetOuroborosArtwork")&&root.click(hospital)&&root.readbacks===3,"idle art and callback restored");
                    root.need(root.restorations===0,"no restore");
                    restore.label="VALIDATE FOR RESTORE";
                    root.need(!restore.repeatArtwork,"validation not repeat");
                    console.info("REPEAT_SPECIALTY_NATIVE_PASS");Qt.callLater(()=>Qt.exit(0));return;
                }
                root.phase++;
            }catch(e){console.error("REPEAT_SPECIALTY_NATIVE_FAIL",String(e));Qt.callLater(()=>Qt.exit(1));}
        }
    }
 }
}
