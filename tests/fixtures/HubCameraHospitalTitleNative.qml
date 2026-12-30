import QtQuick
import QtTest
import Quickshell
import "widgets"
import "widgets/WidgetPositionPolicy.js" as Position
import "services/tesseract" as Spatial
ShellRoot {
 id:h
 readonly property bool restore:Quickshell.env("PA_SHARED_TITLE_PHASE")==="restore"
 readonly property var owners:[hub,camera,hospital]
 readonly property var ids:["hub","camera","hospital"]
 readonly property var levels:["large","expanded","width-1"]
 property int index:0
 property int phase:0
 property int ticks:0
 property var expected:null
 property string peers:""
 TestEvent{id:pointer}
 Spatial.WidgetGeometryStore{id:store}
 ApolloHubW{id:hub;screen:Quickshell.screens[0];geometryStore:store}
 CameraW{id:camera;screen:Quickshell.screens[0];geometryStore:store;dockCenterX:400}
 HospitalW{id:hospital;screen:Quickshell.screens[0];geometryStore:store}
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const a=find(c,n);if(a)return a;}return null;}
 function findFrame(i,n){if(!i)return null;if(i.managedTitleDragObjectName===n&&typeof i.titleDragSnapshot==="function")return i;for(const c of i.children||[]){const a=findFrame(c,n);if(a)return a;}return null;}
 function check(ok,why){if(!ok){console.error("HUB_CAMERA_HOSPITAL_TITLE_FAIL",ids[index],phase,why);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function pose(w){const p=w.placementOwner;return JSON.stringify([p.requestedPosition,p.left,p.top,p.positionLocked,p.dimensionLocked,p.storedLevel]);}
 function peerPose(){return JSON.stringify(owners.filter((w,i)=>i!==index).map(w=>pose(w)));}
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
 function matches(w){const p=w.placementOwner;return p.requestedPosition?.output===expected.output&&p.requestedPosition?.x===expected.x&&p.requestedPosition?.y===expected.y&&w.margins.left===expected.x&&w.margins.top===expected.y;}
 function size(w){return w===hub?w.requestSizeTick(67):w===camera?w.requestChassisLevel("expanded"):w.requestHospitalWidthTick(33);}
 function alter(w){return w===hub?w.requestSizeTick(0):w===camera?w.requestChassisLevel("compact"):w.requestHospitalWidthTick(0);}
 Timer{interval:350;repeat:true;running:true;onTriggered:{
    if(++h.ticks>270){h.check(false,"timeout");return;}
    if(!h.owners.every(w=>w.placementOwner.ready))return;
    if(h.restore){
      if(!h.check(store.storageState==="ready"&&h.ids.every((id,i)=>{const w=h.owners[i],p=w.placementOwner,r=store.document.records[id];return !!r&&r.position&&p.storedLevel===h.levels[i]&&p.requestedPosition?.output===r.position.output&&w.margins.left===r.position.x&&w.margins.top===r.position.y&&p.positionLocked&&p.dimensionLocked&&!w.menuOpen;}),"cold exact three independent placements, locks, size"))return;
      console.info("HUB_CAMERA_HOSPITAL_TITLE_RESTORE_PASS");Qt.quit();return;
    }
    const w=h.owners[h.index],p=w.placementOwner,name=h.ids[h.index]+"PositionDrag",frame=h.findFrame(w.contentItem,name);
    if(h.phase===0){h.peers=h.peerPose();w.menuOpen=true;h.phase++;return;}
    if(!frame)return;
    const grip=h.find(frame,name),cube=h.find(frame,"managedHeaderCube");
    if(h.phase===1){if(!grip?.visible||!p.supported)return;
      if(!h.check(grip.enabled&&grip.width>48,"actual heading grip"))return;
      if(!h.check(h.size(w)&&p.storedLevel===h.levels[h.index],"owner size"))return;h.phase++;return;}
    if(h.phase===2){if(!grip?.visible||!p.supported)return;if(h.gesture(w,frame,grip))h.phase++;return;}
    if(h.phase===3){if(!h.check(h.matches(w)&&h.peerPose()===h.peers,"owner moves only its own surface"))return;
      if(w===camera){const args=w.zoomWebArgs("inspect");if(!h.check(Number(args[args.indexOf("--x")+1])===w.margins.left+w.glowGutter+w.zoomActorLeft&&Number(args[args.indexOf("--y")+1])===w.margins.top+w.frameTopInset+w.zoomActorTop,"existing Zoom guest target observes both actual margins (no guest launched)"))return;}
      if(w===hospital&&!h.check(w.margins.top===w.panelTopMargin&&w.margins.bottom===w.notificationBottomGap,"fixed full-height frame vertical alignment retained"))return;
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
      if(h.index===h.owners.length){console.info("HUB_CAMERA_HOSPITAL_TITLE_NATIVE_PASS");Qt.quit();}
    }
 }}
}
