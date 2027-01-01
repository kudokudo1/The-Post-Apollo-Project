import QtQuick
import QtTest
import Quickshell
import qs.services.notifications
import "widgets/notifications"
ShellRoot {
    id:h
    property string phase:Quickshell.env("PA_REPORT_PHASE")||Quickshell.env("SOUL_SNAP_PHASE")||"write"
    property int step:0
    property int ticks:0
    property bool waiting:false
    TestEvent{id:pointer}
    QtObject{
        id:weather
        property bool ready:false
        property date lastUpdated:new Date()
        property string tempF:"71"
        property string feelsLikeF:"69"
        property string condition:"Light rain"
        property string weatherCode:"296"
        property real cloudCover:70
        property real uvIndex:2
        property string humidity:"66"
        property string windMph:"12"
        property string windDirection:"NW"
        property bool aqiReady:true
        property real aqi:87
        property string aqiLabel:"MODERATE"
        property real pm25:14.3
        property real pm10:28.4
        property string localObservationDateTime:""
        property real localObservationAnchorMs:0
        property var dailyForecast:[]
    }
    QtObject{
        id:space
        property bool ready:false
        property real kp:4.7
        property string kpLabel:"ACTIVE"
        property real solarWindSpeed:540.3
        property real magneticFieldBt:7.5
        property real magneticFieldBz:-6.4
        property string bzLabel:"SOUTH"
        property real solarFlux:173
        property string kpTime:new Date().toISOString()
        property string solarWindTime:new Date().toISOString()
        property string magneticFieldTime:new Date().toISOString()
        property string solarFluxTime:new Date().toISOString()
    }
    QtObject{id:systemTelemetry;signal refreshed();property string errorText:"";property var systemRows:[]}
    CpuPlusSystemNotificationProducer{id:systemOwner;telemetry:systemTelemetry}
    WeatherReportNotificationProducer{id:wr;weatherService:weather}
    SolarReportNotificationProducer{id:sr;spaceService:space}
    NotificationsHubW{id:hub;screen:Quickshell.screens[0];menuOpen:true;weatherReportOwner:wr;solarReportOwner:sr;systemReportOwner:systemOwner}
    function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const x=find(c,n);if(x)return x;}return null;}
    function get(n){return find(hub.contentItem,n);}
    function fail(text){console.error("REPORT_CONTROLS_FAIL",step,text);waiting=true;Qt.callLater(()=>Qt.exit(1));}
    function check(ok,why){if(!ok)fail(why);return ok;}
    function click(i){return !!i&&i.visible&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    function entries(){const out=[];const s=NotificationsService.notifications;for(let i=0;i<s.count;i++){const e=s.get(i);if(["weather-brief","weather-space"].includes(e.sourceId))out.push(e);}return out;}
    function count(source,trigger){return entries().filter(e=>e.sourceId===source&&e.context.trigger===trigger).length;}
    Timer{interval:300;repeat:true;running:true;onTriggered:{
        if(h.waiting)return;if(++h.ticks>140){h.fail("timeout");return;}
        const s=NotificationsService;if(!s.historyReady||!s.policyReady)return;
        const wa=h.get("reportAutomatic_weather"),sa=h.get("reportAutomatic_solar"),wm=h.get("reportManual_weather"),sm=h.get("reportManual_solar"),bay=h.get("notificationReportControls");
        const sys=h.get("reportManual_system");if(!wa||!sa||!wm||!sm||!bay||!sys)return;
        if(h.phase==="read"){
            if(h.step===0){if(!h.check(!s.weatherReportAuto&&s.solarReportAuto&&h.entries().length===4&&h.entries().filter(e=>e.sourceId==="weather-brief").every(e=>e.iconRole==="weather-condition"),"actual persisted independent auto prefs and four report receipts"))return;weather.ready=true;space.ready=true;h.step++;return;}
            if(h.step===1){wr.maybePublish();sr.maybePublish();if(!h.check(h.entries().length===4,"cold restart never repeats daily or manual reports"))return;console.info("REPORT_CONTROLS_PASS read");Qt.quit();return;}
        }
        if(h.step===0){
            if(!h.check(s.weatherReportAuto&&s.solarReportAuto&&!wm.enabled&&!sm.enabled&&h.click(wa)&&h.click(sa)&&!s.weatherReportAuto&&!s.solarReportAuto,"actual auto controls independent and unavailable manual guarded"))return;
            weather.ready=true;space.ready=true;hub.requestWindowWidth("compact");h.step++;return;}
        if(h.step===1){
            if(!h.check(h.entries().length===0&&wm.enabled&&sm.enabled,"auto off, actual sources become ready, no automatic posting"))return;
            const w=wm.mapToItem(bay,0,0),q=sm.mapToItem(bay,0,0),z=sys.mapToItem(bay,0,0);if(!h.check(w.x+wm.width<=bay.width&&q.x+sm.width<=bay.width&&z.x+sys.width<=bay.width&&z.y>q.y&&q.y>w.y&&!sys.enabled,"compact actual three bay rows fit; System unavailable honestly"))return;
            if(!h.check(h.click(wm)&&h.click(sm),"actual manual button pointer"))return;h.step++;return;}
        if(h.step===2){
            if(!h.check(h.entries().length===2&&h.count("weather-brief","manual")===1&&h.count("weather-space","manual")===1&&wr.manualStatus==="STORED"&&sr.manualStatus==="STORED","exactly one real manual report per source"))return;
            const w=h.entries().find(e=>e.sourceId==="weather-brief"),z=h.entries().find(e=>e.sourceId==="weather-space");
            if(!h.check(w.metrics.temperatureF===71&&w.metrics.weatherCode===296&&w.iconRole==="weather-condition"&&/^apollo-\d{13}-[1-9]\d*$/.test(w.id)&&z.metrics.kp===4.7&&z.metrics.solarFluxSfu===173,"actual admitted weather and NOAA typed data"))return;
            if(!h.check(h.click(wa)&&s.weatherReportAuto&&!s.solarReportAuto,"weather auto toggle rearm only weather"))return;h.step++;return;}
        if(h.step===3){
            if(!h.check(h.count("weather-brief","automatic")===1&&h.count("weather-space","automatic")===0&&h.click(sa)&&s.solarReportAuto,"weather auto independently admits one existing daily event"))return;h.step++;return;}
        if(h.step===4){
            wr.maybePublish();sr.maybePublish();
            if(!h.check(h.entries().length===4&&h.count("weather-space","automatic")===1&&h.click(wa)&&!s.weatherReportAuto,"daily dedup and weather off persists independently"))return;
            weather.lastUpdated=new Date(Date.now()-3600000);h.step++;return;}
        if(h.step===5){
            if(!h.check(!wm.enabled&&sm.enabled&&!wr.manualReport()&&wr.manualStatus==="DATA UNAVAILABLE"&&h.entries().length===4,"stale weather cannot post; solar still available"))return;
            const key=s.sourceKey("weather-space","SOLAR REPORT");if(!h.check(s.setBlocked(key,"weather-space","SOLAR REPORT",true)&&h.click(sm)&&sr.manualStatus==="REFUSED BY POLICY"&&h.entries().length===4,"manual respects central source BLOCK; no history mutation"))return;
            s.setBlocked(key,"weather-space","SOLAR REPORT",false);
            h.waiting=true;if(!bay.grabToImage(img=>{img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/notification-report-controls.png");h.waiting=false;h.step=6;}))h.fail("capture");return;}
        if(h.step===6){if(s.policyStatus!=="saved"||s.historyStatus!=="saved")return;console.info("REPORT_CONTROLS_PASS write");Qt.quit();}
    }}
}
