import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
 id:h
 property int phase:0
 property int ticks:0
 TestEvent{id:pointer}
 CameraW{id:camera;screen:Quickshell.screens[0];menuOpen:true;dockCenterX:400}
 function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children??[]){const a=find(c,n);if(a)return a;}return null;}
 function click(i,button){return i&&pointer.mouseClick(i,i.width/2,i.height/2,button,Qt.NoModifier,0);}
 function check(ok,why){if(!ok){console.error("ZOOM_RIGHT_NATIVE_FAIL",phase,why);Qt.exit(1);}return ok;}
 Timer{interval:200;repeat:true;running:true;onTriggered:{
   if(++h.ticks>80){h.check(false,"timeout");return;}
   const b=h.find(camera.contentItem,"cameraMode_zoom");
   if(!b||!camera.statusReport||camera.busy)return;
   if(h.phase===0){
      if(!h.check(camera.activeView==="capture"&&camera.zoomClientStatus===null&&camera.zoomWebState==="NOT_STARTED","fresh native click doesn't require cached installation"))return;
      if(!h.check(h.click(b,Qt.LeftButton),"actual left-click"))return;h.phase++;return;
   }
   if(h.phase===1){
      if(camera.zoomLaunchState!=="VISIBLE")return;
      if(!h.check(camera.activeView==="zoom"&&camera.zoomSurface==="native"&&camera.zoomWebState==="NOT_STARTED","native focus without entering web mode"))return;
      if(!h.check(h.click(b,Qt.RightButton),"actual right-click"))return;h.phase++;return;
   }
   if(h.phase===2){
      if(camera.zoomWebBusy||!camera.zoomWebState.includes("FIXTURE_WEB"))return;
      if(!h.check(camera.activeView==="zoom"&&camera.zoomSurface==="web"&&camera.zoomLaunchState==="VISIBLE","actual web mode selected separately"))return;
      console.info("ZOOM_RIGHT_NATIVE_PASS");Qt.quit();
   }
 }}
}

