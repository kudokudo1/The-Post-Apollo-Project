import QtQuick
import QtTest
import Quickshell
import "widgets"
import "widgets/notifications"
import "services/input"
import "services/input/ControlMenuActionPolicy.js" as Policy
ShellRoot{
    id:h
    property int step:0
    property int ticks:0
    property int actions:0
    TestEvent{id:pointer}
    TabletPadOwner{id:owner;onActionRequested:action=>{if(Policy.dispatch(action,{notifications:()=>hub.toggle()}))h.actions++;}}
    NotificationsHubW{id:hub;screen:Quickshell.screens[0]}
    CpuPlusW{id:cpu;screen:Quickshell.screens[0];systemTelemetry:null;fanControl:null;tabletPadOwner:owner}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children??[]){const r=find(c,n);if(r)return r;}return null;}
    function byKey(i,k){if(!i)return null;if(i.visible&&i.modelData?.key===k&&i.isSelected!==undefined)return i;for(const c of i.children??[]){const r=byKey(c,k);if(r)return r;}return null;}
    function get(n){return find(cpu.contentItem,n);}
    function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    function check(ok,why){if(!ok){console.error("TABLET_PAD_ACTION_FAIL",why);Qt.exit(1);}return ok;}
    Timer{interval:250;repeat:true;running:true;onTriggered:{
        if(++h.ticks>120){h.check(false,"timeout "+h.step+" "+owner.status+" actions="+h.actions+" hub="+hub.menuOpen);return;}
        if(h.step===0){cpu.menuOpen=true;cpu.selectMode(6);h.step++;return;}
        if(h.step===1){const tab=h.byKey(cpu.contentItem,"TABLET");if(!tab)return;if(!h.check(h.click(tab)&&cpu.settingsSubMode==="TABLET","actual Tablet selector"))return;h.step++;return;}
        if(h.step===2){if(!h.check(h.click(h.get("cpuTabletPadOpen"))&&cpu.tabletPadMode,"actual pad panel open"))return;h.step++;return;}
        if(h.step===3){if(!h.check(h.click(h.get("cpuPadDiscover")),"actual explicit discover"))return;h.step++;return;}
        if(h.step===4){
            if(owner.status!=="ready")return;
            if(!h.check(owner.devices.length===1&&owner.devices[0].identifier==="0:0:PA_Synthetic_Pad"&&!owner.draft.length&&!hub.menuOpen,"native capability exact and no default bindings"))return;
            if(!h.check(h.click(h.get("cpuPadDevice_0")),"actual pad device select"))return;h.step++;return;
        }
        if(h.step===5){
            const b=h.get("cpuPadControl_button_0_0");if(!b)return;const pane=h.get("cpuTabletPad_controls"),last=h.get("cpuPadControl_strip_0_1");if(!h.check(last.mapToItem(pane,0,0).y-b.mapToItem(pane,0,0).y>=150,"actual distinct pad control hit rows"))return;
            if(!h.check(owner.controls.length===6&&owner.group.modes===2,"buttons and two direction controls per axis"))return;
            for(let i=0;i<4;i++)if(!h.check(h.click(b),"actual fixed action cycle"))return;
            if(!h.check(owner.draft.length===1&&owner.draft[0].action==="notifications"&&owner.draft[0].kind==="button"&&owner.draft[0].index===0&&!owner.armed&&!hub.menuOpen,"explicit local draft before arm "+JSON.stringify(owner.draft)))return;
            h.step++;return;
        }
        if(h.step===6){
            if(!h.check(h.click(h.get("cpuPadMode_1"))&&owner.selectedMode===1&&owner.actionFor(owner.controls[0])==="none","actual different mode retains no binding"))return;
            h.step++;return;
        }
        if(h.step===7){
            if(!h.check(h.click(h.get("cpuPadMode_0"))&&owner.selectedMode===0&&owner.actionFor(owner.controls[0])==="notifications","actual mode switch restores exact draft"))return;
            h.step++;return;
        }
        if(h.step===8){if(!h.check(h.click(h.get("cpuPadArm")),"actual explicit Arm"))return;h.step++;return;}
        if(h.step===9){
            if(!hub.menuOpen)return;
            if(!h.check(owner.armed&&h.actions===1,"real native pad event opens actual Notifications owner"))return;
            cpu.menuOpen=false;h.step++;return;
        }
        if(h.step===10){
            if(owner.status!=="revoked")return;
            if(!h.check(h.actions===1&&hub.menuOpen&&!owner.armed,"wrong mode/duplicate/unmapped ignored; unplug revokes without another action"))return;
            console.info("TABLET_PAD_ACTION_NATIVE_PASS");Qt.quit();
        }
    }}
}
