import QtQuick
import Quickshell
import qs.components
import "widgets/messanger" as Social
import "widgets/messanger/SocialExternalHeaderPolicy.js" as Policy
ShellRoot {
    FloatingWindow {
        id: lab
        visible: true
        width: 1000
        height: 700
        color: Colors.black
        property int phase: 0
        property var sample: makeSample(false)
        readonly property var layout: Policy.layout(sample)
        function makeSample(v2) {
            const host={x:-1920,y:110,width:1000,height:700};
            const guest={x:-1809,y:111+(v2?56:0),width:888,height:698-(v2?56:0)};
            return {open:true,external:true,requested:v2,hostId:81,guestId:92,
                hostVisible:true,guestVisible:true,hostShell:"xdg_shell",guestShell:"xdg_shell",
                rail:110,inset:1,epoch:1,requestId:2,host:host,guest:guest,
                ack:v2?{protocol:"header-v2",active:true,hostId:81,guestId:92,epoch:1,
                    requestId:2,rail:110,inset:1,reserve:56,host:host,guest:guest}:null};
        }
        function check(ok,detail) {
            if(!ok){console.error("SOCIAL_EXTERNAL_HEADER_NATIVE_FAIL "+detail);clock.stop();Qt.quit();return false;}
            return true;
        }
        mask: Social.SocialExternalInputRegion { id: inputRegion; layout: lab.layout }
        WindowPanelFrame {
            id: frame
            anchors.fill: parent
            managed: true
            managedChrome.visible: lab.layout.state === "V2"
            managedChrome.z: 20
            managedHeaderTop: 11
            managedDividerTopGap: 10
            managedBodyGap: 0
            managedHeaderTitleReserve: 64
            widgetName: "Messaging"
            widgetHeading: "SOCIAL // EXTERNAL FIXTURE"
            managedHeadingColor: Colors.magenta
            managedDividerColor: Colors.cyan
            currentSize: "sway"
            sizeOptions: [{id:"sway",label:"SWAY MANAGED"}]
            glowVisible: false
            Rectangle { x:0; y:lab.layout.headerHeight; width:110; height:Math.max(0,lab.height-y); color:Colors.black }
        }
        Timer {
            id: clock
            interval: 150
            repeat: true
            running: true
            onTriggered: {
                if(lab.phase===0){
                    if(!lab.check(lab.layout.state==="V1"&&!frame.managedChrome.visible&&inputRegion.width===110&&inputRegion.y===0&&inputRegion.height===700&&inputRegion.headerRegion.width===0,"v1 rail"))return;
                    lab.sample=lab.makeSample(true);
                }else if(lab.phase===1){
                    if(!lab.check(lab.layout.state==="V2"&&frame.managedChrome.visible&&frame.managedBodyTop===56&&inputRegion.width===110&&inputRegion.y===56&&inputRegion.height===644&&inputRegion.headerRegion.width===1000&&inputRegion.headerRegion.height===56,"v2 header and region"))return;
                    lab.sample=Object.assign({},lab.sample,{epoch:2});
                }else if(lab.phase===2){
                    if(!lab.check(lab.layout.state==="HOLD"&&!frame.managedChrome.visible&&inputRegion.width===0&&inputRegion.headerRegion.width===0,"stale receipt"))return;
                    lab.sample=Object.assign({},lab.makeSample(true),{requested:false});
                }else if(lab.phase===3){
                    if(!lab.check(lab.layout.state==="HOLD"&&inputRegion.width===0,"no implicit downgrade"))return;
                    lab.sample=lab.makeSample(false);
                }else if(lab.phase===4){
                    if(!lab.check(lab.layout.state==="V1"&&inputRegion.height===700&&inputRegion.headerRegion.width===0,"legacy redock"))return;
                    lab.sample=Object.assign({},lab.makeSample(true),{phone:true});
                }else if(lab.phase===5){
                    if(!lab.check(lab.layout.state==="OUT_OF_SCOPE"&&inputRegion.width===0&&!frame.managedChrome.visible,"phone excluded"))return;
                    lab.sample=Object.assign({},lab.makeSample(true),{open:false});
                }else if(lab.phase===6){
                    if(!lab.check(lab.layout.state==="CLOSED"&&inputRegion.width===0&&inputRegion.headerRegion.width===0,"closed"))return;
                    console.info("SOCIAL_EXTERNAL_HEADER_NATIVE_PHASE 6");
                    console.info("SOCIAL_EXTERNAL_HEADER_NATIVE_PASS");clock.stop();Qt.quit();return;
                }
                console.info("SOCIAL_EXTERNAL_HEADER_NATIVE_PHASE "+lab.phase);lab.phase++;
            }
        }
    }
}
