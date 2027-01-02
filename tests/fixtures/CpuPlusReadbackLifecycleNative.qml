import QtQuick
import QtQuick.Window
import QtTest
import Quickshell
import Quickshell.Io
import "widgets/cpuplus"
import "services/display"
import "services/diagnostics"
import qs.services.input
ShellRoot {
 Window {
    id:h;width:440;height:700;visible:true
    property int phase:0
    property int ticks:0
    property bool stepping:false
    TestEvent{id:pointer}
    CpuPlusAdvancedPolicyPane{id:advanced;width:420;x:10;y:10;visible:h.phase<5}
    CpuPlusZramPolicyPane{id:zram;width:420;x:10;y:10;visible:h.phase>=5;sample:({rows:[{name:"/dev/zram0",size:8388608}]});operationBusy:false}
    SwayDisplaySettings{id:display}
    DiagnosticReportArchive{id:archive}
    Process{id:fixtureWrite;onExited:(code,status)=>{if(code!==0||status!==0){console.error("CPUPLUS_READBACK_FIXTURE_WRITE_FAILED",code);Qt.callLater(()=>Qt.exit(1));}}}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const x of i.children??[]){const r=find(x,n);if(r)return r;}return null}
    function phaseOf(button){return find(button,"repeatLoadingOuroborosArtwork")?.phase??""}
    function click(item){return !!item&&pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function need(ok,msg){if(!ok)throw Error(msg)}
    Timer{interval:180;repeat:true;running:true;onTriggered:{
        if(h.stepping)return;h.stepping=true;
        try{
            if(++h.ticks>100)throw Error("timeout "+h.phase);
            const a=h.find(advanced,"cpuplusAdvancedRefresh"),z=h.find(zram,"cpuplusZramRefresh");
            switch(h.phase){
            case 0:h.need(h.phaseOf(a)==="idle"&&h.click(a),"actual advanced read button");h.need(h.phaseOf(a)==="running","advanced started");break;
            case 1:if(advanced.busy)return;h.need(h.phaseOf(a)==="success"&&advanced.observation?.cachePressure===100,"actual synthetic proc sample accepted");break;
            case 2:{
                const root=Quickshell.env("PA_READBACK_FIXTURE_ROOT");
                h.need(root.startsWith("/var/tmp/")&&root.endsWith("/fixture"),"private synthetic root");
                fixtureWrite.exec(["/usr/bin/python3","-B","-I","-c","import pathlib,sys; p=pathlib.Path(sys.argv[1]); assert p.name=='fixture'; (p/'vm'/'vfs_cache_pressure').write_text('invalid\\n')",root]);break;
            }
            case 3:if(fixtureWrite.running)return;h.need(h.click(a)&&h.phaseOf(a)==="running","actual retry before malformed read");break;
            case 4:if(advanced.busy)return;h.need(h.phaseOf(a)==="failure"&&!advanced.observation,"malformed actual sample fails");break;
            case 5:zram.selectDevice("/dev/zram0");h.need(h.phaseOf(z)==="running","exact selected device read starts");break;
            case 6:if(zram.readPhase==="running")return;h.need(h.phaseOf(z)==="success"&&zram.observation?.actual==="lz4","actual synthetic sysfs response");h.need(h.click(z)&&h.phaseOf(z)==="running","explicit zram refresh");zram.operationBusy=true;h.need(zram.readPhase==="cancelled","invalidated by operation owner");break;
            case 7:if(!zram.received||!zram.exited)return;h.need(zram.readPhase==="cancelled"&&!zram.observation,"late exact read cannot publish invalidated device");h.need(display.readPhase==="idle"&&display.refresh()&&display.readPhase==="running","private Sway actual GET_OUTPUTS");break;
            case 8:if(display.busy)return;h.need(display.readPhase==="success"&&display.outputs.length===1,"actual private output inventory accepted: "+display.readPhase+" "+display.statusText+" "+display.outputs.length);h.need(archive.readPhase==="idle"&&archive.invoke({action:"list"})&&archive.readPhase==="running","actual private archive list");break;
            case 9:if(archive.busy)return;h.need(archive.readPhase==="success"&&archive.rows.length===0,"exact empty synthetic archive read");h.need(KeyboardLockSettings.inspectReadPhase==="idle"&&KeyboardLockSettings.inspectHost()&&KeyboardLockSettings.inspectReadPhase==="running","private missing keyboard config inspection");break;
            case 10:if(KeyboardLockSettings.inspecting)return;h.need(KeyboardLockSettings.inspectReadPhase==="failure"&&KeyboardLockSettings.hostStatus==="unavailable","missing private config fails");{
                const root=Quickshell.env("PA_READBACK_FIXTURE_ROOT");
                h.need(root.startsWith("/var/tmp/")&&root.endsWith("/fixture"),"private synthetic root");
                fixtureWrite.exec(["/usr/bin/python3","-B","-I","-c","import pathlib,sys; p=pathlib.Path(sys.argv[1]); assert p.name=='fixture'; dest=p.parent/'config'/'sway'; dest.mkdir(parents=True,exist_ok=True); (dest/'config').write_text('# synthetic config without include')",root]);break;
            }
            case 11:if(fixtureWrite.running)return;h.need(KeyboardLockSettings.inspectHost()&&KeyboardLockSettings.inspectReadPhase==="running","retry private config only");break;
            case 12:if(KeyboardLockSettings.inspecting)return;h.need(KeyboardLockSettings.inspectReadPhase==="success"&&KeyboardLockSettings.hostStatus==="not_installed"&&!KeyboardLockSettings.applying,"verified status only, no apply: "+KeyboardLockSettings.inspectReadPhase+" "+KeyboardLockSettings.hostStatus+" "+KeyboardLockSettings.hostError);console.info("CPUPLUS_READBACK_LIFECYCLE_NATIVE_PASS");Qt.callLater(()=>Qt.exit(0));return;
            }
            h.phase++;
        }catch(e){console.error("CPUPLUS_READBACK_LIFECYCLE_NATIVE_FAIL",h.phase,String(e));Qt.callLater(()=>Qt.exit(1));}
        finally{h.stepping=false}
    }}
 }
}
