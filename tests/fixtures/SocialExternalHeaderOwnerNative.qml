import QtQuick
import Quickshell
import qs.components
import "widgets/messanger" as Social

ShellRoot {
    FloatingWindow {
        id: lab
        visible: true
        width: 1000
        height: 700
        color: Colors.black
        property int phase: 0
        property int count: 0
        property int failures: 0
        property string operation: ""
        property var envelope: null
        property var sample: null
        function fixture(v2,request) {
            const h={x:-1920,y:110,width:1000,height:700};
            const g={x:-1809,y:111+(v2?56:0),width:888,height:698-(v2?56:0)};
            return {open:true,external:true,hostId:81,guestId:92,hostVisible:true,guestVisible:true,
                hostShell:"xdg_shell",guestShell:"xdg_shell",rail:110,inset:1,
                epoch:1,requestId:request,host:h,guest:g};
        }
        function ack(s) {
            return {protocol:"header-v2",active:true,epoch:s.epoch,requestId:s.requestId,
                hostId:s.hostId,guestId:s.guestId,rail:s.rail,inset:s.inset,reserve:56,
                host:s.host,guest:s.guest};
        }
        function reply(op,v2,ok,extra) {
            if (!check(operation===op,"expected "+op+" got "+operation)) return false;
            const s=fixture(v2,envelope.requestId);
            return owner.reply(Object.assign({operation:op,ok:ok,sample:s,ack:ack(s),
                epoch:envelope.epoch,requestId:envelope.requestId,sequence:envelope.sequence,
                legacyReturned:op==="restoreLegacy"||op==="cancelLegacy"||op==="probe"&&!ok},extra||{}));
        }
        function check(ok,detail) {
            if (!ok) {
                console.error("SOCIAL_EXTERNAL_OWNER_FAIL "+detail);
                clock.stop(); Qt.quit(); return false;
            }
            return true;
        }
        function active(request) {
            if (!check(owner.begin(fixture(false,request)),"begin")) return false;
            if (!check(reply("probe",false,true),"probe")) return false;
            if (!check(reply("releaseLegacy",false,true),"release")) return false;
            if (!check(reply("redockV2",true,true),"redock")) return false;
            return check(reply("admit",true,true),"admit");
        }
        Social.SocialExternalHeaderOwner {
            id: owner
            deadlineMs: 5000
            receiptLeaseMs: 260
            onOperationRequested: function(op, value) {
                lab.operation=op; lab.envelope=value; lab.count++;
            }
            onRecoveryRequired: function(reason) { lab.failures++; }
        }
        mask: Social.SocialExternalInputRegion { id: region; layout: owner.layout }
        WindowPanelFrame {
            id: frame
            anchors.fill: parent
            managed: true
            managedChrome.visible: owner.layout.state==="V2"
            managedHeaderTop: 11
            managedDividerTopGap: 10
            managedBodyGap: 0
            managedHeaderTitleReserve: 64
            widgetName: "Messaging"
            widgetHeading: "SOCIAL // OWNER FIXTURE"
            managedHeadingColor: Colors.magenta
            managedDividerColor: Colors.cyan
            currentSize: "sway"
            sizeOptions: [{id:"sway",label:"SWAY MANAGED"}]
            glowVisible: false
        }
        Timer {
            id: clock
            interval: 100
            repeat: true
            running: true
            onTriggered: {
                switch(lab.phase) {
                case 0:
                    if(!lab.check(owner.maySwitch && !frame.managedChrome.visible,"idle"))return;
                    if(!lab.check(owner.begin(lab.fixture(false,1)),"unsupported begin"))return;
                    if(!lab.check(!lab.reply("probe",false,false,{unchanged:true}) && owner.maySwitch,"old compositor"))return;
                    if(!lab.check(!owner.begin(lab.fixture(false,1)),"request replay"))return;
                    if(!lab.check(owner.begin(lab.fixture(false,2)),"begin 2"))return;
                    if(!lab.check(!lab.reply("probe",false,true,{sequence:lab.envelope.sequence-1}) && owner.phase==="PROBING","stale reply"))return;
                    if(!lab.check(lab.reply("probe",false,true),"probe 2"))return;
                    if(!lab.check(lab.reply("releaseLegacy",false,true),"release 2"))return;
                    if(!lab.check(lab.reply("redockV2",true,true),"redock 2"))return;
                    if(!lab.check(!owner.maySwitch && !frame.managedChrome.visible,"before ack"))return;
                    if(!lab.check(lab.reply("admit",true,true),"admit 2"))return;
                    break;
                case 1:
                    if(!lab.check(owner.phase==="ACTIVE" && frame.managedChrome.visible &&
                        frame.managedBodyTop===56 && region.headerRegion.width===1000 &&
                        region.headerRegion.height===56 && region.y===56,"active region"))return;
                    if(!lab.check(!owner.leave() && owner.phase==="REVOKING","defer switch"))return;
                    if(!lab.check(lab.reply("revoke",true,true),"revoke"))return;
                    if(!lab.check(!owner.maySwitch && owner.phase==="RESTORING","wait for restore"))return;
                    if(!lab.check(lab.reply("restoreLegacy",false,true) && owner.maySwitch,"legacy restored"))return;
                    if(!lab.check(owner.begin(lab.fixture(false,3)),"begin cancellation"))return;
                    if(!lab.check(lab.reply("probe",false,true),"probe cancel"))return;
                    if(!lab.check(lab.reply("releaseLegacy",false,true),"release cancel"))return;
                    if(!lab.check(!owner.leave(),"leave mid redock"))return;
                    if(!lab.check(lab.reply("redockV2",true,true) && owner.phase==="RESTORING","no admit after leave"))return;
                    if(!lab.check(lab.reply("restoreLegacy",false,true) && owner.maySwitch,"cancel restore"))return;
                    if(!lab.check(owner.begin(lab.fixture(false,4)),"early cancel"))return;
                    if(!lab.check(!owner.leave(),"leave during probe"))return;
                    if(!lab.check(lab.reply("probe",false,true) && owner.phase==="RESTORING" && !owner.maySwitch,"cancel pending"))return;
                    if(!lab.check(lab.reply("cancelLegacy",false,true) && owner.maySwitch,"cancel returned"))return;
                    if(!lab.active(5))return;
                    break;
                case 2:
                    if(!lab.check(owner.phase==="ACTIVE","active for refresh"))return;
                    let moved=lab.fixture(true,5);
                    moved.host.x+=30;moved.guest.x+=30;
                    if(!lab.check(owner.requestHeartbeat(),"heartbeat request"))return;
                    if(!lab.check(!lab.reply("heartbeat",true,true,{sequence:lab.envelope.sequence-1}),"stale heartbeat"))return;
                    if(!lab.check(lab.reply("heartbeat",true,true,{sample:moved,ack:lab.ack(moved)}),"fresh heartbeat"))return;
                    break;
                case 3:
                    if(!lab.check(owner.phase==="ACTIVE" && owner.layout.guest.x===-1779,"moved layout"))return;
                    owner.invalidate("provider disappeared");
                    if(!lab.check(owner.phase==="HOLD" && !owner.maySwitch,"forced hold"))return;
                    if(!lab.check(!owner.recover(lab.fixture(true,5),true),"reject wrong restore"))return;
                    if(!lab.check(!owner.recover(lab.fixture(false,5),false),"reject unknown pair"))return;
                    if(!lab.check(owner.recover(lab.fixture(false,5),true),"explicit recovery"))return;
                    if(!lab.active(6))return;
                    break;
                case 4:
                case 5:
                    break;
                case 6:
                    if(!lab.check(owner.phase==="HOLD" && !owner.maySwitch &&
                        !frame.managedChrome.visible && region.headerRegion.width===0 &&
                        region.width===0 && lab.failures===2,"expired receipt"))return;
                    if(!lab.check(owner.recover(lab.fixture(false,6),true),"expiry recovery"))return;
                    console.info("SOCIAL_EXTERNAL_OWNER_PHASE 6");
                    console.info("SOCIAL_EXTERNAL_OWNER_PASS");clock.stop();Qt.quit();return;
                }
                console.info("SOCIAL_EXTERNAL_OWNER_PHASE "+lab.phase);lab.phase++;
            }
        }
    }
}
