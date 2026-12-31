import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot{
    id:h
    property int step:0
    property int ticks:0
    TestEvent{id:pointer}
    CpuPlusW{id:cpu;screen:Quickshell.screens[0];systemTelemetry:null;fanControl:null}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children??[]){const r=find(c,n);if(r)return r;}return null;}
    function byKey(i,k){if(!i)return null;if(i.visible&&i.modelData?.key===k&&i.isSelected!==undefined)return i;for(const c of i.children??[]){const r=byKey(c,k);if(r)return r;}return null;}
    function get(n){return find(cpu.contentItem,n);}
    function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    function check(ok,why){if(!ok){console.error("CPU_TABLET_FAIL",why);Qt.exit(1);}return ok;}
    Timer{interval:350;repeat:true;running:true;onTriggered:{
        if(++h.ticks>80){h.check(false,"timeout");return;}
        if(h.step===0){cpu.menuOpen=true;cpu.selectMode(6);h.step++;return;}
        if(h.step===1){const tab=h.byKey(cpu.contentItem,"TABLET");if(!tab)return;if(!h.check(h.click(tab)&&cpu.settingsSubMode==="TABLET","actual settings Tablet selector"))return;h.step++;return;}
        if(h.step===2){
            const devices=h.get("cpuTabletSettings_devices"),output=h.get("cpuTabletSettings_output"),details=h.get("cpuTabletSettings_details");
            if(!devices||!output||!details||devices.owner.busy)return;
            if(!h.check(devices.owner===output.owner&&output.owner===details.owner&&!h.get("cpuTabletMapPreview").enabled,"one owner and no unqualified host writes"))return;
            const owner=devices.owner,name=cpu.screen.name;
            owner.devices=[{identifier:"synthetic:tablet",name:"Synthetic Tablet",verified:true,incarnation:1,generation:2,mapping:{kind:"output",output:name},matrix:[1,0,0,0,1,0]}];
            owner.outputs=[{name:name,generation:3,transform:"normal",rect:{x:0,y:0,width:cpu.screen.width,height:cpu.screen.height}}];
            h.step++;return;
        }
        if(h.step===3){
            if(!h.check(h.click(h.get("cpuTabletDevice_0"))&&h.click(h.get("cpuTabletOutput_0"))&&h.get("cpuTabletCalibrate").enabled,"actual exact device and display selection"))return;
            h.step++;return;
        }
        if(h.step===4){
            const region=h.get("cpuTabletMapRegion");h.get("cpuTabletSettings_output").reveal(region);
            if(!h.check(!!region&&h.click(region),"actual region button pointer"))return;
            h.step++;return;
        }
        if(h.step===5){
            const owner=h.get("cpuTabletSettings_output").owner;
            if(!h.check(owner.stagedMapping?.kind==="region"&&!h.get("cpuTabletCalibrate").enabled,"actual region draft: "+JSON.stringify(owner.stagedMapping)))return;
            const prior=owner.regionDraft[2],button=h.get("cpuTabletRegionMinus_2");h.get("cpuTabletSettings_output").reveal(button);
            if(!h.check(h.click(button)&&owner.regionDraft[2]===prior-16,"actual native region width control"))return;
            if(!h.check(!owner.stageRegion(0,0,999999,100)&&owner.regionDraft[2]===prior-16,"outside output refusal"))return;
            h.get("cpuTabletSettings_output").reveal(h.get("cpuTabletMapWhole"));
            if(!h.check(h.click(h.get("cpuTabletMapWhole")),"actual whole-output pointer"))return;
            h.step++;return;
        }
        if(h.step===6){
            if(!h.check(h.click(h.get("cpuTabletCalibrate"))&&cpu.tabletCalibrationOpen,"actual selected-display calibration opens"))return;
            h.step++;return;
        }
        if(h.step===7){
            cpu.menuOpen=false;
            if(!h.check(!cpu.tabletCalibrationOpen,"close CPU++ cancels overlay"))return;
            console.info("CPU_TABLET_SETTINGS_NATIVE_PASS");Qt.quit();
        }
    }}
}
