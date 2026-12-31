import QtQuick
import Quickshell
import qs.services.camera
import qs.services.notifications
import "widgets"
import "widgets/notifications"
import "modules"
ShellRoot {
 id:h
 property int phase:0
 property int ticks:0
 property int unexpectedLaunch:0
 property int providerCalls:0
 property string nativeId:"fixture-zoom-native"
 property string webId:"fixture-zoom-web"
 property string deepId:"fixture-zoom-deep"
 CameraW{id:camera;screen:Quickshell.screens[0];dockCenterX:400}
 Tray{id:tray;visible:false}
 AppControlW{id:launcher;screen:Quickshell.screens[0];systemTelemetry:null;fanControl:null;menuOpen:false}
 NotificationsHubW{id:hub;screen:Quickshell.screens[0];menuOpen:false}
 Connections { target:NotificationsService
   function onApolloNavigationRequested(route) {
     if(route.widget==="camera"&&route.view==="zoom")camera.openZoomFromNavigation(route.surface);
   }
 }
 function check(ok,why){if(!ok){console.error("ZOOM_NAV_NATIVE_FAIL",phase,why);Qt.exit(1);}return ok;}
 function readyNative(){return camera.menuOpen&&!camera.busy&&camera.zoomSurface==="native"&&camera.zoomLaunchState==="VISIBLE";}
 Timer{interval:220;repeat:true;running:true;onTriggered:{
   if(++h.ticks>150){h.check(false,"timeout");return;}
   if(!NotificationsService.historyReady||!NotificationsService.policyReady)return;
   if(h.phase===0){
      if(!h.check(!tray.openZoomFromTray({id:"unrelated",title:"Zoom"})&&!camera.menuOpen,"reject arbitrary title"))return;
      if(!h.check(tray.openZoomFromTray({id:"us.zoom.Zoom"})&&camera.menuOpen,"exact tray route"))return;h.phase++;return;
   }
   if(h.phase===1){
      if(!h.readyNative())return;camera.menuOpen=false;
      launcher.launchApplication({id:"us.zoom.Zoom.desktop",name:"Zoom",command:["flatpak","run","us.zoom.Zoom"],execute:()=>{h.unexpectedLaunch++}});
      if(!h.check(camera.menuOpen&&h.unexpectedLaunch===0,"actual launcher owner intercepts exact identity"))return;h.phase++;return;
   }
   if(h.phase===2){
      if(!h.readyNative())return;camera.menuOpen=false;
      NotificationsService.pushRich({id:h.nativeId,source:"Zoom Workplace",sourceId:"us.zoom.Zoom",category:"generic",severity:"normal",title:"Synthetic notice",message:"Fixture"});
      if(!h.check(hub.openNotificationDestination(h.nativeId,"us.zoom.Zoom","Zoom Workplace","")==="apollo-view"&&camera.menuOpen,"native notification fallback route"))return;h.phase++;return;
   }
   if(h.phase===3){
      if(!h.readyNative())return;camera.menuOpen=false;
      NotificationsService.pushRich({id:h.deepId,source:"Zoom",sourceId:"us.zoom.Zoom",category:"generic",severity:"normal",title:"Synthetic meeting",message:"Fixture"});
      const live=Object.assign({},NotificationsService.liveExternalNotifications);
      live[h.deepId]={routeDisabled:false,updateQueued:false,expiresAt:Date.now()+60000,notification:{actions:[{identifier:"default",invoke:()=>{h.providerCalls++}}]}};
      NotificationsService.liveExternalNotifications=live;
      if(!h.check(hub.openNotificationDestination(h.deepId,"us.zoom.Zoom","Zoom","")==="native-default"&&h.providerCalls===1&&!camera.menuOpen,"exact provider callback preserved"))return;
      NotificationsService.pushRich({id:h.webId,source:"Chromium",sourceId:"chromium",websiteHost:"app.zoom.us",category:"generic",severity:"normal",title:"Synthetic web notice",message:"Fixture"});
      if(!h.check(hub.openNotificationDestination(h.webId,"chromium","Chromium","app.zoom.us")==="apollo-view"&&camera.menuOpen&&camera.zoomSurface==="web","exact browser-origin fallback goes to web widget"))return;h.phase++;return;
   }
   if(h.phase===4){
      if(camera.zoomWebBusy||!camera.zoomWebState.includes("FIXTURE_WEB"))return;
      if(!h.check(h.providerCalls===1&&h.unexpectedLaunch===0,"provider preserved, owner used once per explicit route"))return;
      console.info("ZOOM_NAV_NATIVE_PASS");Qt.quit();
   }
 }}
}

