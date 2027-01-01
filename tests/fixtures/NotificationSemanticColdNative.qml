import QtQuick
import Quickshell
import Quickshell.Io
import qs.services.notifications
import "widgets/notifications"
ShellRoot{
 id:r
 property string phase:Quickshell.env("PA_SEMANTIC_PHASE")
 property int ticks:0;property int step:0;property string liveWeatherId:"";property double liveCreated:0
 property string seedPng:"iVBORw0KGgoAAAANSUhEUgAAACgAAAAoCAIAAAADnC86AAAALklEQVR4nO3NMQ0AAAgDsPnXhidmgoSnSf8msz/EYrFYLBaLxWKxWCwWi8XiOwW1GjVmrls2QgAAAABJRU5ErkJggg=="
 NotificationsHubW{id:hub;screen:Quickshell.screens[0];menuOpen:r.phase==="cold"}
 FileView{id:seedFile;path:Quickshell.dataPath("notifications-history.json");atomicWrites:true;onSaved:{if(r.phase==="seed"){console.info("SEMANTIC_ICON_SEED_PASS");Qt.quit();}}}
 Component.onCompleted:if(Quickshell.env("PA_SEMANTIC_PRIVATE")!=="YES_SYNTHETIC_ONLY")Qt.exit(3)
 function fail(msg){console.error("SEMANTIC_ICON_FAIL",msg);Qt.exit(1);}
 function all(item,name){if(!item)return [];let out=item.objectName===name?[item]:[];for(const child of item.children||[])out=out.concat(all(child,name));return out;}
 function entry(id){const s=NotificationsService,i=s.indexOfNotification(s.notifications,id);return i>=0?s.notifications.get(i):null;}
 property string startupId:"apollo-startup-aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
 property string weatherId:"apollo-weather-report-2026-12-29"
 property string legacyId:"apollo-weather-report-2026-12-28"
 property string providerId:"synthetic-provider-avatar"
 function liveRecord(code,stamp,desc){const date=new Date(),pad=n=>String(n).padStart(2,"0"),day=date.getFullYear()+"-"+pad(date.getMonth()+1)+"-"+pad(date.getDate());return {id:"apollo-weather-report-"+day,sourceId:"weather-brief",source:"WEATHER REPORT",category:"internal",title:"Live condition",message:desc,metrics:{temperatureF:60,weatherCode:code,condition:desc,solar:"day",moonPhase:"unknown"},context:{eventType:"weather-daily-report",localDay:day,trigger:"automatic",observedAtUtc:new Date(stamp).toISOString()}};}
 function seed(){const t=Date.now()-100000;const base={category:"internal",severity:"normal",state:"resolved",createdAt:t,updatedAt:t,resolvedAt:t+1,appIcon:"/obsolete/missing-icon.svg",imagePreview:r.seedPng};return {version:1,maxHistoryEntries:300,notifications:[
  Object.assign({},base,{id:r.startupId,source:"APOLLO",sourceId:"apollo-startup",title:"Old reload",message:"Old startup",context:{origin:"apollo",domain:"system",eventType:"startup-report",generation:"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}}),
  Object.assign({},base,{id:r.weatherId,source:"WEATHER REPORT",sourceId:"weather-brief",title:"Old rain",message:"Old weather",context:{eventType:"weather-daily-report",localDay:"2026-12-29",observedAtUtc:"2026-12-29T12:00:00Z"},metrics:{temperatureF:61,weatherCode:296,condition:"Rain",solar:"day",moonPhase:"unknown"}}),
  Object.assign({},base,{id:r.legacyId,source:"WEATHER REPORT",sourceId:"weather-brief",title:"Old unknown condition",message:"Legacy",context:{eventType:"weather-daily-report",localDay:"2026-12-28",observedAtUtc:"2026-12-28T12:00:00Z"},metrics:{temperatureF:60,condition:"UNKNOWN"}}),
  Object.assign({},base,{id:r.providerId,source:"Provider",sourceId:"provider",title:"Provider photo",message:"Synthetic local image",category:"im.received",messagePresentation:true,messageAvatarProvided:true,appIcon:"provider",context:{}})]};}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
  r.ticks++;if(r.ticks>60){r.fail("timeout phase="+r.phase+" step="+r.step);return;}
  const s=NotificationsService;if(!s.historyReady||!s.policyReady)return;
  if(r.phase==="seed"&&r.step===0){r.step=1;s.historyEnabled=false;seedFile.setText(JSON.stringify(r.seed()));return;}
  if(r.phase!=="cold")return;
  const startup=r.entry(r.startupId),weather=r.entry(r.weatherId),legacy=r.entry(r.legacyId),provider=r.entry(r.providerId);
  if(!startup||!weather||!legacy||!provider)return;
  if(startup.iconRole!=="apollo-reload"||weather.iconRole!=="weather-condition"||legacy.iconRole!=="weather-condition"||provider.iconRole!=="message-signal"||startup.appIcon||weather.imagePreview||provider.imagePreview!==r.seedPng||startup.state!=="resolved"||weather.state!=="resolved"||(r.step<2&&s.activeNotifications.count)){r.fail("legacy data or lifecycle");return;}
  const entries=r.all(hub.contentItem,"notificationHistoryEntry");const st=entries.find(e=>e.notificationId===r.startupId),we=entries.find(e=>e.notificationId===r.weatherId),le=entries.find(e=>e.notificationId===r.legacyId),pr=entries.find(e=>e.notificationId===r.providerId);if(r.step===0&&(!st||!we||!le||!pr))return;
  const reload=r.all(st,"notificationCurrentReloadGlyph")[0],rain=r.all(we,"notificationCurrentWeatherArtwork")[0],unknown=r.all(le,"notificationCurrentWeatherGlyph")[0],avatar=r.all(pr,"notificationHubArtwork")[0];
  if(r.step===0){if(!reload||!rain||!unknown||!avatar||!rain.available||!r.all(unknown,"notificationUnknownWeatherInstrument")[0]?.item?.available||avatar.status!==Image.Ready)return;
   if(reload.interactive||reload.keyboardNavTarget||unknown.conditionState.label!=="UNKNOWN CONDITION"||!r.all(unknown,"notificationUnknownWeatherInstrument")[0]?.item?.available||r.all(unknown,"notificationUnknownWeatherInstrument")[0].item.fahrenheit!==60||rain.conditionState.label!=="RAIN"||!avatar.source.toString().startsWith("data:image/png;base64,")){r.fail("canonical artwork/fallback safety");return;}
   hub.menuOpen=false;r.step=1;r.ticks=0;
  }else if(r.step===1&&r.ticks>4){if(r.all(hub.contentItem,"hubSemanticIcon").some(x=>x.artworkLoaded)){r.fail("hidden renderer retained");return;}console.info("SEMANTIC_ICON_COLD_PASS exact legacy typed role, current Weather/Reload component, original provider bytes, unknown fallback and hidden unload");
    hub.menuOpen=true;hub.searchQuery="Live condition";const first=r.liveRecord(296,Date.now(),"Rain");r.liveWeatherId=first.id;if(!s.upsertWeatherReport(first)){r.fail("live weather first");return;}r.step=2;r.ticks=0;
  }else if(r.step===2){const e=r.entry(r.liveWeatherId),live=entries.find(x=>x.notificationId===r.liveWeatherId),art=live?r.all(live,"notificationCurrentWeatherArtwork")[0]:null;if(!e||!art||!art.available)return;if(e.eventRevision!==1||art.conditionState.label!=="RAIN"){r.fail("live initial current icon");return;}r.liveCreated=e.createdAt;const updated=r.liveRecord(338,Date.now()+1000,"Snow");if(!s.upsertWeatherReport(updated)){r.fail("live update");return;}r.step=3;r.ticks=0;
  }else if(r.step===3){const e=r.entry(r.liveWeatherId),live=entries.find(x=>x.notificationId===r.liveWeatherId),art=live?r.all(live,"notificationCurrentWeatherArtwork")[0]:null;if(!e||!art||!art.available)return;if(e.eventRevision!==2||e.createdAt!==r.liveCreated||e.iconRole!=="weather-condition"||art.conditionState.label!=="SNOW / SLEET"){r.fail("live canonical artwork revision");return;}console.info("SEMANTIC_ICON_LIVE_PASS same rolling Weather ID updated current condition artwork from rain to snow");Qt.quit();}
 }}
}
