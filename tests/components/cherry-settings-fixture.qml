import QtQuick
import QtQuick.Window
import Quickshell
import "widgets/forest/ui2" as UI
ShellRoot {
    id:root
    property bool failed:false
    property var ticket:Object.freeze({id:"settings-fixture"})
    property var events:[]
    function check(ok,reason){if(!ok){failed=true;console.error("CHERRY_SETTINGS_FAIL "+reason);}}
    Window {
        visible:true;width:440;height:380
        UI.CherrySettingsPanel {
            id:panel
            anchors.fill:parent
            verifyObservation:(o,r,t,a)=>o===root.ticket&&r===2&&t==="CHERRY"
            onPreferenceRequested:(o,r,a,v)=>root.events=root.events.concat([{action:a,value:v}])
        }
    }
    Timer {
        interval:200;running:true;repeat:false
        onTriggered:{
            const trees={};
            for(const k of ["CHERRY","MAPLE","BRISTLECONE_PINE","CEDAR","MACINTOSH"])
                trees[k]={small:"",big:"",form:"AUTO",reasoning:0};
            panel.trees=trees;
            panel.allowedActions=["FORM","SMALL","BIG","REASONING","SPOKEN_REPLIES","SAVE"];
            root.check(!panel.capture()&&!panel.request(null,"FORM","BIG"),"default held");
            panel.observation=root.ticket;panel.observationCurrent=true;panel.revision=2;
            panel.inventoryStatus="REACHABLE";panel.models=[{name:"fixture:local"}];
            const c=panel.capture();
            root.check(panel.request(c,"SMALL","fixture:local")&&!panel.request(c,"BIG","unknown"),"installed model only");
            root.check(panel.request(c,"FORM","AUTO")&&!panel.request(c,"FORM","INVALID"),"existing form policy");
            root.check(panel.request(c,"REASONING",3)&&!panel.request(c,"REASONING",4),"existing reasoning policy");
            root.check(panel.request(c,"SPOKEN_REPLIES",true)&&!panel.request(c,"SPOKEN_REPLIES","true"),"explicit boolean");
            root.check(panel.request(c,"SAVE",null)&&!panel.request(c,"LOAD",null),"action scope");
            root.check(root.events.length===5&&panel.choice.form==="AUTO"&&!panel.spokenReplies,"intent only");
            panel.revision=3;
            root.check(!panel.request(c,"FORM","BIG"),"stale revision refused");
            panel.revision=2;panel.observation={id:"settings-fixture"};
            root.check(!panel.request(panel.capture(),"FORM","BIG"),"copied observation refused");
            if(!root.failed)console.info("CHERRY_SETTINGS_PASS");
            Qt.quit();
        }
    }
}
