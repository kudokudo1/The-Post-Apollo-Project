import QtQuick
import Quickshell
import Quickshell.Io
import qs.services.notifications
import "modules" as Modules
import "widgets/notifications"
ShellRoot {
 id:r
 Modules.Notifications{id:popup;screen:Quickshell.screens[0]}
 NotificationsHubW{id:hub;screen:Quickshell.screens[0];menuOpen:false}
 QtObject{id:weather;property bool ready:false;property date lastUpdated:new Date();property bool aqiReady:true;property date aqiLastUpdated:new Date();property int tempF:60;property int feelsLikeF:59;property string condition:"Cloudy";property int humidity:52;property int windMph:5;property string windDirection:"NW";property int aqi:20;property string aqiLabel:"GOOD";property real pm25:3;property real pm10:5}
 WeatherReportNotificationProducer{weatherService:weather}
 property bool senderReady:false;property bool replaced:false;property int ticks:0;property int phase:0;property int serial:0;property string targetId:"";property double created:0;property int initialEpoch:-1;property real heldRemaining:0;property string weatherId:""
 Component.onCompleted:if(Quickshell.env("PA_ROLLING_PRIVATE_TEST")!=="YES_SYNTHETIC_ONLY")Qt.exit(3)
 Process{id:sender;command:["/usr/bin/env","PA_NOTIFICATION_PRIVATE_BUS=YES_SYNTHETIC_ONLY","/usr/bin/python3","tests/notifications/native_rolling_sender.py"];stdout:SplitParser{onRead:l=>{console.info(l);if(l==="ROLLING_READY")r.senderReady=true;if(l==="ROLLING_REPLACED")r.replaced=true;}}}
 function fail(m){console.error("FINANCE_PHYSICAL_FAIL",m);Qt.exit(1);}
 function history(id){const s=NotificationsService,i=s.indexOfNotification(s.notifications,id);return i>=0?s.notifications.get(i):null;}
 function rows(source){const s=NotificationsService,out=[];for(let i=0;i<s.notifications.count;i++){const e=s.notifications.get(i);if(e.source===source)out.push(e);}return out;}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
  r.ticks++;if(r.ticks>100){r.fail("timeout "+r.phase);return;}const s=NotificationsService;
  if(r.phase===0&&r.ticks>=8&&s.policyReady&&s.historyReady&&Quickshell.env("PA_ROLLING_COLD")==="1"){
   const rr=r.rows("Synthetic Rolling"),updated=rr.find(e=>e.message==="Updated target with photo");
   if(rr.length!==2||!updated||updated.eventRevision!==2||!updated.attachmentPreviewJson||s.inlineReplyCapability(updated.id)||s.indexOfNotification(s.activeNotifications,updated.id)>=0||s.rollingDismissedIds.length<1){r.fail("cold history revision/tombstone");return;}
   weather.lastUpdated=new Date();weather.aqiLastUpdated=new Date();weather.ready=true;r.phase=8;r.ticks=0;
  }else if(r.phase===8&&r.ticks>5){if(r.rows("WEATHER REPORT").length){r.fail("cold dismissed weather resurfaced");return;}console.info("FINANCE_PHYSICAL_NATIVE_PASS cold retained snapshot revision/media and rolling dismissal; no active native callback");Qt.quit();}
  else if(r.phase===0&&r.ticks>=8&&s.policyReady&&s.historyReady){s.normalTimeoutMs=5000;sender.running=true;r.phase=1;}
  else if(r.phase===1&&r.senderReady&&popup.popupPointerReady){const rr=r.rows("Synthetic Rolling");const target=rr.find(e=>e.message==="Initial target");if(rr.length!==2||!target)return;r.targetId=target.id;r.created=target.createdAt;r.initialEpoch=s.inlineReplyCapability(target.id)?.epoch??-1;if(r.initialEpoch<0){r.fail("initial native capability");return;}console.info("FINANCE_POINTER_READY "+JSON.stringify({serial:++r.serial,kind:"move",x:1700,y:55}));r.phase=2;}
  else if(r.phase===2&&s.popupExpirationHold?.id===r.targetId){r.heldRemaining=s.popupExpirationHold.remaining;r.phase=3;}
  else if(r.phase===3&&r.replaced){const e=r.history(r.targetId);if(e?.eventRevision!==2)return;
   const rr=r.rows("Synthetic Rolling");if(rr.length!==2||e.title!=="Updated title"||e.message!=="Updated target with photo"||e.createdAt!==r.created||!e.attachmentPreviewJson||s.inlineReplyCapability(r.targetId)||s.dispatchInlineReply(r.targetId,r.initialEpoch,"duplicate")||s.popupExpirationHold?.remaining!==r.heldRemaining){r.fail("native revision identity/media/hold");return;}
   console.info("FINANCE_POINTER_READY "+JSON.stringify({serial:++r.serial,kind:"move",x:10,y:500}));weather.lastUpdated=new Date();weather.aqiLastUpdated=new Date();weather.ready=true;r.phase=4;}
  else if(r.phase===4){const wr=r.rows("WEATHER REPORT");if(wr.length!==1)return;r.weatherId=wr[0].id;if(wr[0].eventRevision!==1){r.fail("weather first");return;}weather.tempF=64;weather.lastUpdated=new Date(Date.now()+1000);weather.aqi=40;weather.aqiLastUpdated=new Date(Date.now()+1000);r.phase=5;}
  else if(r.phase===5){const wr=r.rows("WEATHER REPORT");if(wr.length!==1||wr[0].eventRevision<2)return;if(wr[0].id!==r.weatherId||wr[0].eventRevision!==2||wr[0].metrics.temperatureF!==64||wr[0].metrics.aqi!==40){r.fail("weather revision");return;}hub.dismissNotification(r.weatherId);weather.tempF=67;weather.lastUpdated=new Date(Date.now()+2000);r.phase=6;r.ticks=0;}
  else if(r.phase===6&&r.ticks>5){if(r.rows("WEATHER REPORT").length||!s.rollingDismissedIds.includes(r.weatherId)){r.fail("dismissed topic resurrected");return;}s.saveHistory();r.phase=7;r.ticks=0;}
  else if(r.phase===7&&r.ticks>4){console.info("FINANCE_PHYSICAL_NATIVE_PASS stable native replacement, independent same-title event, exact media, stale reply refused, hover budget preserved, internal Weather revision and dismissal");Qt.quit();}
 }}
}
