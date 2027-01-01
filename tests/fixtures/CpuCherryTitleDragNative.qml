import QtQuick
import QtTest
import Quickshell
import "widgets"
import "modules"
import "widgets/WidgetPositionPolicy.js" as Position
import "services/tesseract" as Spatial
ShellRoot {
 id:h
 readonly property bool restore:Quickshell.env("PA_SHARED_TITLE_PHASE")==="restore"
 readonly property var owners:[cpu,cherry]
 readonly property var ids:["cpu","cherry"]
 property int index:0
 property int phase:0
 property int ticks:0
 property var expected:null
 property string peers:""
 TestEvent{id:pointer}
 Spatial.WidgetGeometryStore{id:store}
 CpuPlusW{id:cpu;screen:Quickshell.screens[0];geometryStore:store;systemTelemetry:null;fanControl:null}
 HyperVoice{id:cherry;screen:Quickshell.screens[0];geometryStore:store;heldCompactPreview:false;allowDevelopmentChat:false}
 function windowFor(w){return w===cherry?cherry.audioPatchWindow:cpu;}
 function placement(w){return w===cherry?cherry:cpu.placementOwner;}
 function origin(w){const win=windowFor(w);return {x:win.anchors.left?win.margins.left:win.screen.width-win.width-win.margins.right,y:win.anchors.top?win.margins.top+(w===cpu?cpu.instrumentTopReservation:0):win.screen.height-win.height-win.margins.bottom};}
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const a=find(c,n);if(a)return a;}return null;}
 function findFrame(i,n){if(!i)return null;if(i.managedTitleDragObjectName===n&&typeof i.titleDragSnapshot==="function")return i;for(const c of i.children||[]){const a=findFrame(c,n);if(a)return a;}return null;}
 function check(ok,why){if(!ok){console.error("CPU_CHERRY_TITLE_FAIL",index,phase,why);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function pose(w){const p=placement(w);return JSON.stringify([p.requestedPosition,origin(w),p.positionLocked,p.dimensionLocked]);}
 function peerPose(){return pose(owners[1-index]);}
 function click(i,button=Qt.LeftButton){return i&&pointer.mouseClick(i,i.width/2,i.height/2,button,Qt.NoModifier,0);}
 function gesture(w,frame,grip){
    const snap=frame.titleDragSnapshot();if(!check(!!snap,"real frozen geometry"))return false;
    const x=snap.left,y=snap.screenHeight-snap.bottom-snap.height,dx=x+40<=snap.areaX+snap.areaWidth-snap.width?40:-40,dy=y+24<=snap.areaY+snap.areaHeight-snap.height?24:-24;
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
 function matches(w){const p=placement(w),a=origin(w);return p.requestedPosition?.output===expected.output&&p.requestedPosition?.x===expected.x&&p.requestedPosition?.y===expected.y&&a.x===expected.x&&a.y===expected.y;}
 Timer{interval:300;repeat:true;running:true;onTriggered:{
    if(++h.ticks>270){h.check(false,"timeout");return;}
    if(!cpu.placementOwner.ready||!cherry.geometryReady)return;
    if(h.restore){
      if(!h.check(store.storageState==="ready"&&h.ids.every((id,i)=>{const w=h.owners[i],p=h.placement(w),r=store.document.records[id];return !!r&&r.position&&p.requestedPosition?.output===r.position.output&&h.origin(w).x===r.position.x&&h.origin(w).y===r.position.y&&p.positionLocked&&p.dimensionLocked&&!w.menuOpen;}),"cold exact two independent placements and locks"))return;
      console.info("CPU_CHERRY_TITLE_RESTORE_PASS");Qt.quit();return;
    }
    const w=h.owners[h.index],p=h.placement(w),name=h.ids[h.index]+"PositionDrag",frame=h.findFrame(h.windowFor(w).contentItem,name);
    if(h.phase===0){h.peers=h.peerPose();w.menuOpen=true;h.phase++;return;}
    if(!frame)return;
    if(w===cpu&&!h.check(cpu.displayName==="APOLLO CONSOLE"&&frame.widgetName===cpu.displayName&&frame.widgetHeading===cpu.displayName+" // "+cpu.currentModeDisplayName,"actual Apollo Console title, existing geometry identity"))return;
    const grip=h.find(frame,name),cube=h.find(frame,"managedHeaderCube");
    if(h.phase===1){if(!grip?.visible)return;if(!h.check(grip.enabled&&grip.width>48,"actual shared heading grip"))return;
      if(h.gesture(w,frame,grip))h.phase++;return;}
    if(h.phase===2){if(!h.check(h.matches(w)&&h.peerPose()===h.peers,"owner moves only its own surface"))return;
      if(h.index===0&&!h.check(w.audioPatchFace.x>=h.expected.x&&w.audioPatchFace.y>=h.expected.y,"RCA face follows actual new origin"))return;
      if(!h.check(h.click(grip,Qt.RightButton),"actual right reset"))return;h.phase++;return;}
    if(h.phase===3){if(!grip?.visible)return;if(!h.check(!p.requestedPosition,"default pose restored"))return;if(h.gesture(w,frame,grip))h.phase++;return;}
    if(h.phase===4){if(!h.check(h.matches(w)&&h.click(cube,Qt.MiddleButton),"actual Tesseract control"))return;h.phase++;return;}
    if(h.phase===5){if(!h.check(frame.managedManagementOpen&&!grip.enabled&&frame.requestLocks(true,true),"management and real locks"))return;h.phase++;return;}
    if(h.phase===6){const refused=h.index===0?!p.request(p.outputScreen.name,0,0):!p.requestPosition(p.screen.name,0,0);
      if(!h.check(p.positionLocked&&p.dimensionLocked&&refused&&!w.requestSizeTick(67)&&store.storageState!=="saving","locks block owner writes"))return;
      if(!h.check(frame.persistenceAvailable&&frame.requestGeometrySave(false),"explicit save"))return;h.phase++;return;}
    if(h.phase===7){if(store.storageState==="saving")return;
      const rec=store.document.records[h.ids[h.index]];
      if(!h.check(store.storageState==="ready"&&rec?.positionLocked&&rec.dimensionLocked&&rec.position.x===h.expected.x&&rec.position.y===h.expected.y&&h.peerPose()===h.peers,"per-owner disk acknowledgement"))return;
      w.menuOpen=false;h.index++;h.phase=0;
      if(h.index===h.owners.length){console.info("CPU_CHERRY_TITLE_NATIVE_PASS exact=1 independent=1 reset=1 locks=1");Qt.quit();}
    }
 }}
}
