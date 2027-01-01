import QtQuick
import QtQuick.Window
import Quickshell
import "../../../widgets/cpuplus"
ShellRoot {
    id:root
    property int phase:0
    readonly property bool cold:Quickshell.env("PA_MOUSE_BUTTON_PHASE")==="read"
    Window{
        width:330;height:900;visible:true
        CpuPlusMouseButtonPane{id:pane;width:330}
    }
    Timer{
        interval:50;repeat:true;running:true
        onTriggered:{
            if(pane.storeState==="error"){console.error("MOUSE_BUTTON_PERSIST_FAIL storage");Qt.quit();return;}
            if(root.phase===0&&["ready","empty"].includes(pane.storeState)&&pane.queryState!=="reading"){
                pane.groups=[{key:"fixture",name:"Fixture Mouse",unique:true,endpoints:[{identifier:"3141:32774:Mouse",name:"Mouse",kind:"pointer",unique:true,codes:[275]}]}];
                if(!pane.selectGroup("fixture")){console.error("MOUSE_BUTTON_PERSIST_FAIL group");Qt.quit();return;}
                if(root.cold){
                    if(pane.rows.length!==1||pane.rows[0].code!==275||pane.rows[0].action!=="git"||!pane.reviewCode.includes("BTN_SIDE")){console.error("MOUSE_BUTTON_PERSIST_FAIL cold");Qt.quit();return;}
                    console.log("MOUSE_BUTTON_PERSIST_COLD_PASS");Qt.quit();return;
                }
                pane.rows=[{slot:0,identifier:"3141:32774:Mouse",kind:"pointer",code:275,action:"git"}];
                if(!pane.save()){console.error("MOUSE_BUTTON_PERSIST_FAIL save");Qt.quit();return;}
                root.phase=1;
            }else if(root.phase===1&&pane.storeState==="ready"&&!pane.dirty){
                console.log("MOUSE_BUTTON_PERSIST_SAVE_PASS");Qt.quit();
            }
        }
    }
}
