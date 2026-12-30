import QtQuick
import QtTest
import Quickshell
import "widgets"
import "widgets/weather"
import "components"
import "widgets/WidgetPositionPolicy.js" as Position
import "services/tesseract" as Spatial
ShellRoot {
 id:h
 readonly property bool restore:Quickshell.env("PA_SHARED_TITLE_PHASE")==="restore"
 readonly property var owners:[app,weather]
 readonly property var ids:["appcontrol","weather"]
 readonly property var levels:["large","medium"]
 property int index:0
 property int phase:0
 property int ticks:0
 property int restoreAttempts:0
 property var expected:null
 property string peers:""
 TestEvent{id:pointer}
 Spatial.WidgetGeometryStore{id:store}
 AppControlW{id:app;screen:Quickshell.screens[0];geometryStore:store;systemTelemetry:null;fanControl:null}
 WeatherStationW{id:weather;screen:Quickshell.screens[0];geometryStore:store;keyboardActive:false}
 AppControlPanel{id:coldPreview;screen:Quickshell.screens[0];visible:false;chassisSizeTick:33}
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const a=find(c,n);if(a)return a;}return null;}
 function findFrame(i,n){if(!i)return null;if(i.managedTitleDragObjectName===n&&typeof i.titleDragSnapshot==="function")return i;for(const c of i.children||[]){const a=findFrame(c,n);if(a)return a;}return null;}
 function check(ok,why){if(!ok){console.error("APP_WEATHER_TITLE_FAIL",ids[index],phase,why);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function pose(w){const p=w.placementOwner;return JSON.stringify([p.requestedPosition,p.left,p.top,p.positionLocked,p.dimensionLocked,p.storedLevel]);}
 function peerPose(){return pose(owners[1-index]);}
 function click(i,button=Qt.LeftButton){return i&&pointer.mouseClick(i,i.width/2,i.height/2,button,Qt.NoModifier,0);}
 function gesture(w,frame,grip){
    const snap=frame.titleDragSnapshot();if(!check(!!snap,"real frozen geometry"))return false;
    const x=snap.left,y=snap.screenHeight-snap.bottom-snap.height,dx=x+44<=snap.areaX+snap.areaWidth-snap.width?44:-44,dy=y+24<=snap.areaY+snap.areaHeight-snap.height?24:-24;
    const target=Position.resolve({x:snap.areaX,y:snap.areaY,width:snap.areaWidth,height:snap.areaHeight},{width:snap.width,height:snap.height},{x:x+dx,y:y+dy});
    if(!check(target.ok,"owner target"))return false;
    expected={output:snap.output,x:Math.round(target.x),y:Math.round(target.y)};
    const before=pose(w),px=grip.width/2,py=grip.height/2;
    pointer.mousePress(grip,px,py,Qt.LeftButton,Qt.NoModifier,20);
    pointer.mouseMove(grip,px+dx/2,py+dy/2,20,Qt.LeftButton,Qt.NoModifier);
    pointer.mouseMove(grip,px+dx,py+dy,20,Qt.LeftButton,Qt.NoModifier);
    if(!check(pose(w)===before,"no move while held"))return false;
    pointer.mouseRelease(grip,px+dx,py+dy,Qt.LeftButton,Qt.NoModifier,20);
    return true;
 }
 function origin(w){return {x:w.anchors.left?w.margins.left:w.screen.width-w.width-w.margins.right,y:w.margins.top};}
 function matches(w){const p=w.placementOwner,a=origin(w);return p.requestedPosition?.output===expected.output&&p.requestedPosition?.x===expected.x&&p.requestedPosition?.y===expected.y&&a.x===expected.x&&a.y===expected.y;}
 function size(w){return w===app?w.requestChassisSizeTick(33):w.requestChassisSize("medium");}
 function alter(w){return w===app?w.requestChassisSizeTick(67):w.requestChassisSize("large");}
 Timer{interval:350;repeat:true;running:true;onTriggered:{
    if(++h.ticks>320){h.check(false,"timeout");return;}
    if(!h.owners.every(w=>w.placementOwner.ready))return;
    if(h.restore){
      if(h.phase===0){
       if(!h.check(store.storageState==="ready"&&h.ids.every((id,i)=>{const w=h.owners[i],p=w.placementOwner,r=store.document.records[id];return !!r&&r.position&&p.storedLevel===h.levels[i]&&p.requestedPosition?.output===r.position.output&&p.positionLocked&&p.dimensionLocked&&!w.menuOpen;}),"cold saved identity and size, no auto-open"))return;
       const rec=store.document.records.appcontrol;coldPreview.chassisPlacement=coldPreview.previewPlacement(rec.position);
       if(!h.check(coldPreview.margins.left===rec.position.x&&coldPreview.margins.top===rec.position.y,"read-only cold preview exact pose"))return;
       app.menuOpen=true;weather.menuOpen=true;h.phase++;return;}
      const exact=h.ids.every((id,i)=>{const r=store.document.records[id],w=h.owners[i],a=h.origin(w);return w.width>0&&w.height>0&&w.placementOwner.custom&&a.x===r.position.x&&a.y===r.position.y;});
      if(!exact&&++h.restoreAttempts<10)return;
      if(!h.check(exact,"cold opened actual owner margins "+JSON.stringify(h.owners.map(w=>({origin:h.origin(w),width:w.width,height:w.height,requested:w.placementOwner.requestedPosition,custom:w.placementOwner.custom})))))return;
      console.info("APP_WEATHER_TITLE_RESTORE_PASS");Qt.quit();return;
    }
    const w=h.owners[h.index],p=w.placementOwner,name=h.ids[h.index]+"PositionDrag",frame=h.findFrame(w.contentItem,name);
    if(h.phase===0){h.peers=h.peerPose();w.menuOpen=true;h.phase++;return;}
    if(!frame)return;
    const grip=h.find(frame,name),cube=h.find(frame,"managedHeaderCube");
    if(h.phase===1){if(!grip?.visible||!p.supported)return;if(!h.check(grip.enabled&&grip.width>48,"actual heading grip"))return;
      if(!h.check(h.size(w)&&p.storedLevel===h.levels[h.index],"owner size"))return;h.phase++;return;}
    if(h.phase===2){if(!grip?.visible||!p.supported)return;if(h.gesture(w,frame,grip))h.phase++;return;}
    if(h.phase===3){
      if(!h.check(h.matches(w)&&h.peerPose()===h.peers,"owner moves only its own surface"))return;
      if(w===weather){const terminal=h.find(w.contentItem,"weatherStationTerminal");if(!h.check(terminal&&terminal.stationMovedX===w.chassisRightMargin-w.margins.right&&terminal.stationMovedY===w.margins.top-w.chassisTopInset,"existing terminal gets exact moved margin delta, no actor launched"))return;w.contextTerminalRequested=true;if(!h.check(!p.supported&&p.custom&&h.matches(w)&&!grip.enabled,"temporary terminal hold retains moved pose"))return;w.contextTerminalRequested=false;}
      if(!h.check(h.click(grip,Qt.RightButton),"actual right reset"))return;h.phase++;return;}
    if(h.phase===4){if(!grip?.visible)return;if(!h.check(!p.requestedPosition&&p.left===p.defaultOrigin.x&&p.top===p.defaultOrigin.y,"default pose restored"))return;if(h.gesture(w,frame,grip))h.phase++;return;}
    if(h.phase===5){if(!h.check(h.matches(w)&&h.click(cube,Qt.MiddleButton),"actual Tesseract control"))return;h.phase++;return;}
    if(h.phase===6){if(!h.check(frame.managedManagementOpen&&!grip.enabled&&frame.requestLocks(true,true),"management and real locks"))return;h.phase++;return;}
    if(h.phase===7){
      if(!h.check(p.positionLocked&&p.dimensionLocked&&!p.request(p.outputScreen.name,0,0)&&!h.alter(w)&&store.storageState!=="saving","locks block owner writes"))return;
      if(!h.check(frame.persistenceAvailable&&frame.requestGeometrySave(false),"explicit save"))return;h.phase++;return;}
    if(h.phase===8){if(store.storageState==="saving")return;
      const rec=store.document.records[h.ids[h.index]];
      if(!h.check(store.storageState==="ready"&&rec?.positionLocked&&rec.dimensionLocked&&rec.level===h.levels[h.index]&&rec.position.x===h.expected.x&&rec.position.y===h.expected.y&&h.peerPose()===h.peers,"per-owner disk acknowledgement"))return;
      w.menuOpen=false;h.index++;h.phase=0;
      if(h.index===h.owners.length){console.info("APP_WEATHER_TITLE_NATIVE_PASS");Qt.quit();}
    }
 }}
}
