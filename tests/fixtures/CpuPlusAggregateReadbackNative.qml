import QtQuick
import QtQuick.Window
import QtTest
import Quickshell
import Quickshell.Io
import "services/system"
import "widgets/cpuplus"
import qs.components as C
ShellRoot {
 Window {
    id:h;width:440;height:640;visible:true
    property int stage:0
    property int ticks:0
    property bool stepping:false
    property int explicitTelemetryOutcomes:0
    property int explicitMemoryOutcomes:0
    TestEvent{id:pointer}
    SystemTelemetry{id:telemetry;contributorDemand:[];periodicIntervalMs:0
        onExplicitReadbackSettled:(ticket,ok)=>h.explicitTelemetryOutcomes++
    }
    CpuPlusMemoryActuatorPane{id:memory;x:10;y:180;width:420;height:440;scanMode:"PAUSED"
        onExplicitReadbackSettled:(ticket,ok)=>h.explicitMemoryOutcomes++
    }
    CpuPlusRefreshAggregate{id:aggregate;telemetryOwner:telemetry;memoryOwner:memory;scopeIdentity:"MEMORY";scopeOpen:true}
    C.Fluoroscope{id:scope;x:10;y:10;width:372;height:200;refreshEnabled:aggregate.available;refreshLifecycle:aggregate.lifecycle;onRefreshRequested:aggregate.request()}
    Process{id:fixtureWrite;onExited:(code,status)=>{if(code!==0||status!==0){console.error("CPU_AGGREGATE_FIXTURE_FAILED");Qt.callLater(()=>Qt.exit(1));}}}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const x of i.children??[]){const r=find(x,n);if(r)return r;}return null}
    function click(){const cuff=find(scope,"fluoroscopeRefreshCuff");return !!cuff&&pointer.mouseClick(cuff,cuff.width/2,cuff.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function need(ok,msg){if(!ok)throw Error(msg)}
    Timer{interval:220;repeat:true;running:true;onTriggered:{
        if(h.stepping)return;h.stepping=true;
        try{
            if(++h.ticks>95)throw Error("timeout "+h.stage);
            switch(h.stage){
            case 0:if(memory.readPhase==="running")return;h.need(memory.readPhase==="success"&&memory.lastGoodSample?.total===32768000,"synthetic existing memory startup read");h.need(h.explicitMemoryOutcomes===0&&h.explicitTelemetryOutcomes===0,"startup read has no explicit ticket");telemetry.refresh();h.need(!aggregate.available,"periodic-style acquisition busy gates cuff");h.click();h.need(telemetry.acquisitionAccounting.attempts===1,"no piggyback or duplicate");break;
            case 1:if(telemetry.loading||telemetry.monitorSettlement)return;h.need(h.explicitTelemetryOutcomes===0&&telemetry.errorText==="","ordinary real collector has no explicit completion");h.need(h.click()&&aggregate.lifecycle.phase==="running"&&telemetry.acquisitionAccounting.attempts===2,"actual cuff starts exact joint collector and memory");break;
            case 2:if(aggregate.lifecycle.busy)return;h.need(aggregate.lifecycle.phase==="success"&&h.explicitTelemetryOutcomes===1&&h.explicitMemoryOutcomes===1,"both exact real synthetic readers settle success");{
                const root=Quickshell.env("PA_READBACK_FIXTURE_ROOT");h.need(root.startsWith("/var/tmp/")&&root.endsWith("/fixture"),"private synthetic root");
                fixtureWrite.exec(["/usr/bin/python3","-B","-I","-c","import pathlib,sys; p=pathlib.Path(sys.argv[1]); assert p.name=='fixture'; (p/'swappiness').write_text('invalid')",root]);break;
            }
            case 3:if(fixtureWrite.running)return;h.need(h.click()&&aggregate.lifecycle.phase==="running","actual retry");break;
            case 4:if(aggregate.lifecycle.busy)return;h.need(aggregate.lifecycle.phase==="failure"&&memory.readPhase==="failure"&&h.explicitTelemetryOutcomes===2&&h.explicitMemoryOutcomes===2,"malformed memory never claims aggregate success");h.need(h.click()&&aggregate.lifecycle.phase==="running","fresh actual retry");aggregate.scopeIdentity="OTHER";h.need(aggregate.lifecycle.phase==="cancelled","context change cancels presentation");break;
            case 5:if(telemetry.loading||telemetry.monitorSettlement||memory.readPhase==="running")return;h.need(aggregate.lifecycle.phase==="cancelled"&&h.explicitTelemetryOutcomes===3&&h.explicitMemoryOutcomes===3,"late exact children cannot overwrite revoked selection");aggregate.memoryOwner=null;h.need(h.click()&&aggregate.lifecycle.phase==="running","single telemetry only");telemetry.expireMonitor();h.need(aggregate.lifecycle.phase==="failure"&&!aggregate.available,"expiry fails and retains actual custody");break;
            case 6:if(telemetry.monitorSettlement)return;h.need(aggregate.lifecycle.phase==="failure"&&h.explicitTelemetryOutcomes===4&&aggregate.available,"expired old callbacks retire without success or duplicate");console.info("CPU_AGGREGATE_READBACK_NATIVE_PASS");Qt.callLater(()=>Qt.exit(0));return;
            }
            h.stage++;
        }catch(e){console.error("CPU_AGGREGATE_READBACK_NATIVE_FAIL",h.stage,String(e),telemetry.errorText);Qt.callLater(()=>Qt.exit(1));}
        finally{h.stepping=false}
    }}
 }
}
