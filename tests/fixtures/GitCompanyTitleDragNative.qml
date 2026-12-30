import QtQuick
import QtTest
import Quickshell
import "widgets"
import "widgets/WidgetPositionPolicy.js" as Position
import "services/tesseract" as Spatial
ShellRoot {
 id:h
 readonly property bool restore:Quickshell.env("PA_SHARED_TITLE_PHASE")==="restore"
 readonly property var owners:[git,company]
 readonly property var ids:["git","company"]
 property int index:0
 property int phase:0
 property int ticks:0
 property var expected:null
 property string peers:""
 TestEvent{id:pointer}
 Spatial.WidgetGeometryStore{id:store}
 Spatial.SpatialWidgetRegistry{id:registry}
 Spatial.SpatialRequestRouter{id:router;registry:registry}
 GitW {id:git;screen:Quickshell.screens[0];geometryStore:store
     Spatial.SpatialWidgetRegistration{registry:registry;owner:git;widgetId:"git";displayName:"GIT"}}
 CompanyNetworkW {id:company;screen:Quickshell.screens[0];geometryStore:store;spatialRouter:router;dockCenterX:1200;chassisTopY:24
     Spatial.SpatialWidgetRegistration{registry:registry;owner:company;widgetId:"company";displayName:"COMPANY"}}
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const a=find(c,n);if(a)return a;}return null;}
 function findFrame(i,n){if(!i)return null;if(i.managedTitleDragObjectName===n&&typeof i.titleDragSnapshot==="function")return i;for(const c of i.children||[]){const a=findFrame(c,n);if(a)return a;}return null;}
 function check(ok,why){if(!ok){console.error("GIT_COMPANY_TITLE_FAIL",index,phase,why);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function pose(w){const p=w.placementOwner;return JSON.stringify([p.requestedPosition,p.left,p.top,p.positionLocked,p.dimensionLocked]);}
 function peerPose(){return pose(owners[1-index]);}
 function click(i,button=Qt.LeftButton){return i&&pointer.mouseClick(i,i.width/2,i.height/2,button,Qt.NoModifier,0);}
 function gesture(w,frame,grip){
    const snap=frame.titleDragSnapshot();if(!check(!!snap,"real frozen geometry"))return false;
    const x=snap.left,y=snap.screenHeight-snap.bottom-snap.height,dx=x+40<=snap.areaWidth-snap.width?40:-40,dy=y+24<=snap.areaHeight-snap.height?24:-24;
    const target=Position.resolve({x:0,y:0,width:snap.areaWidth,height:snap.areaHeight},{width:snap.width,height:snap.height},{x:x+dx,y:y+dy});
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
 function matches(w){const p=w.placementOwner;return p.requestedPosition?.output===expected.output&&p.requestedPosition?.x===expected.x&&p.requestedPosition?.y===expected.y&&w.margins.left===expected.x&&w.margins.top===expected.y;}
 Timer{interval:300;repeat:true;running:true;onTriggered:{
    if(++h.ticks>270){h.check(false,"timeout");return;}
    if(!h.owners.every(w=>w.placementOwner.ready))return;
    if(h.restore){
      if(!h.check(store.storageState==="ready"&&h.ids.every((id,i)=>{const w=h.owners[i],p=w.placementOwner,r=store.document.records[id];return !!r&&r.position&&p.requestedPosition?.output===r.position.output&&w.margins.left===r.position.x&&w.margins.top===r.position.y&&p.positionLocked&&p.dimensionLocked&&!w.menuOpen;}),"cold exact two independent placements and locks"))return;
      console.info("GIT_COMPANY_TITLE_RESTORE_PASS");Qt.quit();return;
    }
    const w=h.owners[h.index],p=w.placementOwner,name=h.ids[h.index]+"PositionDrag",frame=h.findFrame(w.contentItem,name);
    if(h.phase===0){h.peers=h.peerPose();w.menuOpen=true;h.phase++;return;}
    if(!frame)return;
    const grip=h.find(frame,name),cube=h.find(frame,"managedHeaderCube");
    if(h.phase===1){if(!grip?.visible||!p.supported)return;if(!h.check(grip.enabled&&grip.width>48,"actual default heading grip"))return;
      if(h.gesture(w,frame,grip))h.phase++;return;}
    if(h.phase===2){if(!h.check(h.matches(w)&&h.peerPose()===h.peers,"owner moves only its own surface"))return;
      if(!h.check(h.click(grip,Qt.RightButton),"actual right reset"))return;h.phase++;return;}
    if(h.phase===3){if(!grip?.visible)return;if(!h.check(!p.requestedPosition&&p.left===p.defaultOrigin.x&&p.top===p.defaultOrigin.y,"default pose restored"))return;if(h.gesture(w,frame,grip))h.phase++;return;}
    if(h.phase===4){if(!h.check(h.matches(w)&&h.click(cube,Qt.MiddleButton),"actual Tesseract control"))return;h.phase++;return;}
    if(h.phase===5){if(!h.check(frame.managedManagementOpen&&!grip.enabled&&frame.requestLocks(true,true),"management and real locks"))return;h.phase++;return;}
    if(h.phase===6){
      if(!h.check(p.positionLocked&&p.dimensionLocked&&!p.request(p.outputScreen.name,0,0)&&!(h.index===0?git.requestSizeTick(0):company.requestChassisLevel("compact"))&&store.storageState!=="saving","locks block owner writes"))return;
      if(!h.check(frame.persistenceAvailable&&frame.requestGeometrySave(false),"explicit save"))return;h.phase++;return;}
    if(h.phase===7){if(store.storageState==="saving")return;
      const rec=store.document.records[h.ids[h.index]];
      if(!h.check(store.storageState==="ready"&&rec?.positionLocked&&rec.dimensionLocked&&rec.position.x===h.expected.x&&rec.position.y===h.expected.y&&h.peerPose()===h.peers,"per-owner disk acknowledgement"))return;
      w.menuOpen=false;h.index++;h.phase=0;
      if(h.index===h.owners.length){console.info("GIT_COMPANY_TITLE_NATIVE_PASS exact=1 independent=1 reset=1 locks=1");Qt.quit();}
    }
 }}
}
