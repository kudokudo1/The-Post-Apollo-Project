import QtQuick
import QtTest
import Quickshell
import qs.services.notifications
import "widgets/notifications"
ShellRoot{
 id:h
 property string phase:Quickshell.env("PA_REPORT_PHASE")||"write"
 property int step:0
 property int ticks:0
 property bool waiting:false
 TestEvent{id:pointer}
 QtObject{id:telemetry;signal refreshed();property string errorText:"";property var systemRows:[]}
 CpuPlusSystemNotificationProducer{id:owner;telemetry:telemetry}
 NotificationsHubW{id:hub;screen:Quickshell.screens[0];menuOpen:true;systemReportOwner:owner}
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const x=find(c,n);if(x)return x;}return null;}
 function get(n){return find(hub.contentItem,n);}
 function fail(x){console.error("SYSTEM_REPORT_CONTROLS_FAIL",step,x);waiting=true;Qt.callLater(()=>Qt.exit(1));}
 function check(ok,x){if(!ok)fail(x);return ok;}
 function click(i){return !!i&&i.visible&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function entries(){const out=[];const s=NotificationsService.notifications;for(let j=0;j<s.count;j++){const e=s.get(j);if(e.sourceId==="cpu-plus-system")out.push(e);}return out;}
 function count(trigger){return entries().filter(e=>e.context.trigger===trigger).length;}
 function refresh(v){telemetry.systemRows=[{_systemRecord:true,id:"system:cpu",usage:v},{_systemRecord:true,id:"system:memory",usage:23.1}];telemetry.refreshed();}
 Timer{interval:300;repeat:true;running:true;onTriggered:{
    if(h.waiting)return;if(++h.ticks>160){h.fail("timeout");return;}
    const s=NotificationsService;if(!s.historyReady||!s.policyReady)return;
    const a=h.get("reportAutomatic_system"),m=h.get("reportManual_system"),bay=h.get("notificationReportControls");if(!a||!m||!bay)return;
    if(h.phase==="read"){
        if(!h.check(!s.systemReportAuto&&s.weatherReportAuto&&s.solarReportAuto&&h.entries().length===2,"cold saved independent prefs and both real receipts"))return;
        h.refresh(40);owner.maybePublish();if(!h.check(h.entries().length===2,"disabled automatic remains disabled on restart"))return;
        console.info("SYSTEM_REPORT_CONTROLS_NATIVE_PASS read");Qt.quit();return;}
    if(h.step===0){
        if(!h.check(s.systemReportAuto&&s.weatherReportAuto&&s.solarReportAuto&&!m.enabled&&h.click(a)&&!s.systemReportAuto&&s.weatherReportAuto&&s.solarReportAuto,"independent auto and no sample manual"))return;
        h.refresh(12.5);hub.requestWindowWidth("compact");h.step++;return;}
    if(h.step===1){
        if(!h.check(h.entries().length===0&&m.enabled&&m.mapToItem(bay,m.width,m.height).x<=bay.width+.1&&h.click(m),"compact actual pointer manual"))return;
        h.step++;return;}
    if(h.step===2){
        const x=h.entries()[0];if(!h.check(h.count("manual")===1&&x.metrics.cpuPercent===12.5&&x.metrics.memoryPercent===23.1&&owner.manualStatus==="STORED","actual immutable manual record"))return;
        telemetry.systemRows=[{_systemRecord:true,id:"system:cpu",usage:99}]; // no completed sample
        if(!h.check(h.click(a)&&s.systemReportAuto&&h.count("automatic")===1&&h.entries().find(e=>e.context.trigger==="automatic").metrics.cpuPercent===12.5,"automatic existing completed sample only"))return;
        h.refresh(42);owner.maybePublish();if(!h.check(h.entries().length===2&&h.click(a)&&!s.systemReportAuto,"dedup and explicit off"))return;
        h.step++;return;}
    if(h.step===3){if(owner.observationFresh)return;
        if(!h.check(!m.enabled&&!owner.manualReport()&&owner.manualStatus==="DATA UNAVAILABLE"&&h.entries().length===2,"stale sample disables and refuses manual"))return;
        h.refresh(55);h.step++;return;}
    if(h.step===4){const key=s.sourceKey("cpu-plus-system","CPU++");if(!h.check(m.enabled&&s.setBlocked(key,"cpu-plus-system","CPU++",true)&&h.click(m)&&owner.manualStatus==="REFUSED BY POLICY"&&h.entries().length===2,"source block prevents manual admission"))return;
        s.setBlocked(key,"cpu-plus-system","CPU++",false);h.waiting=true;
        bay.grabToImage(img=>{img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/system-report-controls-compact.png");h.waiting=false;h.step=5;});return;}
    if(h.step===5){if(s.policyStatus!=="saved"||s.historyStatus!=="saved")return;console.info("SYSTEM_REPORT_CONTROLS_NATIVE_PASS write");Qt.quit();}
 }}
}
