import QtQuick
import QtTest
import Quickshell
import "widgets"
import "widgets/WidgetPositionPolicy.js" as Position
import "services/tesseract" as Spatial
ShellRoot {
 id:h
 readonly property bool restore:Quickshell.env("PA_SHARED_TITLE_PHASE")==="restore"
 readonly property var owners:[projector,creation,soul,tomograph]
 readonly property var ids:["prism","creation-station","soul","tomograph"]
 readonly property var names:["prismPositionDrag","creationStationPositionDrag","soulPositionDrag","tomographPositionDrag"]
 property int index:0
 property int phase:0
 property int ticks:0
 property var expected:null
 property string peers:""
 property string soulState:""
 TestEvent{id:pointer}
 Spatial.WidgetGeometryStore{id:store}
 Spatial.SpatialWidgetRegistry{id:registry}
 Spatial.SpatialRequestRouter{id:router;registry:registry}
 ProjectorW{id:projector;screen:Quickshell.screens[0];geometryStore:store;spatialRouter:router;widgetRegistry:registry;dockCenterX:166
   Spatial.SpatialWidgetRegistration{registry:registry;owner:projector;widgetId:"projector";displayName:"PROJECTOR"}}
 CreationStationW{id:creation;screen:Quickshell.screens[0];geometryStore:store;spatialRouter:router
   Spatial.SpatialWidgetRegistration{registry:registry;owner:creation;widgetId:"creation-station";displayName:"CREATION STATION"}}
 SoulW{id:soul;screen:Quickshell.screens[0];geometryStore:store;spatialRouter:router
   Spatial.SpatialWidgetRegistration{registry:registry;owner:soul;widgetId:"soul";displayName:"SOUL"}}
 TomographW{id:tomograph;screen:Quickshell.screens[0];geometryStore:store}
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const a=find(c,n);if(a)return a;}return null;}
 function findFrame(i,n){if(!i)return null;if(i.managedTitleDragObjectName===n&&typeof i.titleDragSnapshot==="function")return i;for(const c of i.children||[]){const a=findFrame(c,n);if(a)return a;}return null;}
 function check(ok,why){if(!ok){console.error("SHARED_TITLE_FAIL",index,phase,why);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function pose(w){return JSON.stringify([w.requestedPosition,w.implicitWidth,w.implicitHeight,w.positionLocked]);}
 function peerPose(){return JSON.stringify(owners.filter((w,n)=>n!==index).map(w=>pose(w)));}
 function soulPose(){return JSON.stringify([soul.artboardDraft.boards,soul.artboardDraft.cameraX,soul.artboardDraft.cameraY]);}
 function click(i,button=Qt.LeftButton){return i&&pointer.mouseClick(i,i.width/2,i.height/2,button,Qt.NoModifier,0);}
 function gesture(w,frame,grip){
    const snap=frame.titleDragSnapshot();if(!check(!!snap,"real frozen geometry"))return false;
    const x=snap.outputX+snap.left,y=snap.outputY+snap.screenHeight-snap.bottom-snap.height;
    const dx=x+40<=snap.areaX+snap.areaWidth-snap.width?40:-40,dy=y+14<=snap.areaY+snap.areaHeight-snap.height?14:-14;
    const target=Position.resolve({x:snap.areaX,y:snap.areaY,width:snap.areaWidth,height:snap.areaHeight},{width:snap.width,height:snap.height},{x:x+dx,y:y+dy});
    if(!check(target.ok,"owner placement target"))return false;
    expected={output:snap.output,x:Math.round(target.x),y:Math.round(target.y)};
    const before=pose(w),px=grip.width/2,py=grip.height/2;
    pointer.mousePress(grip,px,py,Qt.LeftButton,Qt.NoModifier,20);
    pointer.mouseMove(grip,px+dx/2,py+dy/2,20,Qt.LeftButton,Qt.NoModifier);
    pointer.mouseMove(grip,px+dx,py+dy,20,Qt.LeftButton,Qt.NoModifier);
    if(!check(pose(w)===before,"no moving layer surface during grab"))return false;
    pointer.mouseRelease(grip,px+dx,py+dy,Qt.LeftButton,Qt.NoModifier,20);
    return true;
 }
 function exact(w){return w.requestedPosition?.output===expected.output&&w.requestedPosition?.x===expected.x&&w.requestedPosition?.y===expected.y;}
 Timer{interval:300;repeat:true;running:true;onTriggered:{
    if(++h.ticks>250){h.check(false,"timeout");return;}
    if(!h.owners.every(w=>w.geometryReady))return;
    if(h.restore){
      if(!h.check(store.storageState==="ready"&&h.ids.every((id,i)=>{const w=h.owners[i],r=store.document.records[id];return !!r&&r.position&&w.requestedPosition?.output===r.position.output&&w.requestedPosition?.x===r.position.x&&w.requestedPosition?.y===r.position.y&&w.positionLocked&&!w.menuOpen;}),"cold all four exact independent locked placements"))return;
      console.info("SHARED_TITLE_RESTORE_PASS");Qt.quit();return;
    }
    const w=h.owners[h.index],name=h.names[h.index],frame=h.findFrame(w.contentItem,name);
    if(h.phase===0){h.peers=h.peerPose();h.soulState=h.soulPose();w.menuOpen=true;h.phase++;return;}
    if(!frame)return;
    const grip=h.find(frame,name),cube=h.find(frame,"managedHeaderCube");
    if(h.phase===1){if(!grip?.visible)return;h.soulState=h.soulPose();if(!h.check(frame.managedTitleDragSupported&&frame.managedTitleInteractionAvailable&&grip.enabled&&grip.width>48,"real shared title grip / default heading"))return;
      const before=h.pose(w);if(!h.check(h.click(grip)&&h.pose(w)===before,"ordinary title click no move"))return;
      if(h.gesture(w,frame,grip))h.phase++;return;}
    if(h.phase===2){if(!h.check(h.exact(w)&&h.peerPose()===h.peers&&h.soulPose()===h.soulState,"move only this independent owner, no artboard edits"))return;
      if(!h.check(h.click(grip,Qt.RightButton),"actual right-click reset"))return;h.phase++;return;}
    if(h.phase===3){if(!grip?.visible)return;if(!h.check(!w.requestedPosition,"reset only this owner"))return;if(h.gesture(w,frame,grip))h.phase++;return;}
    if(h.phase===4){if(!h.check(h.exact(w)&&h.click(cube,Qt.MiddleButton),"move again then actual Tesseract control"))return;h.phase++;return;}
    if(h.phase===5){if(!h.check(frame.managedManagementOpen&&!frame.managedTitleInteractionAvailable&&frame.requestLocks(true,false),"context and lock gate"))return;h.phase++;return;}
    if(h.phase===6){if(!h.check(w.positionLocked&&frame.persistenceAvailable&&frame.requestGeometrySave(false),"explicit geometry save, never automatic"))return;h.phase++;return;}
    if(h.phase===7){if(store.storageState==="saving")return;
      const rec=store.document.records[h.ids[h.index]];
      if(!h.check(store.storageState==="ready"&&rec?.positionLocked&&rec.position.x===h.expected.x&&rec.position.y===h.expected.y&&h.peerPose()===h.peers,"actual per-owner disk acknowledgement"))return;
      w.requestClose(true);h.index++;h.phase=0;
      if(h.index===h.owners.length){console.info("SHARED_TITLE_NATIVE_PASS four=1 default_heading=1 isolated=1 release_only=1 lock_save=1");Qt.quit();}
    }
 }}
}
