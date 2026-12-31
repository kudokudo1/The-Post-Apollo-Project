import QtQuick
import QtTest
import Quickshell
import "modules" as Modules
import "widgets/WidgetPositionPolicy.js" as Position
import "services/tesseract" as Spatial
ShellRoot {
 id:h
 readonly property bool restore:Quickshell.env("PA_SHARED_TITLE_PHASE")==="restore"
 property int phase:0
 property int ticks:0
 property var expected:null
 property string dockWitness:""
 TestEvent{id:pointer}
 Spatial.WidgetGeometryStore{id:store}
 PanelWindow{id:dock;screen:Quickshell.screens[0];anchors{bottom:true;left:true;right:true}
 implicitHeight:70
 Item{id:host;anchors.fill:parent}}
 Modules.Trash{id:trash;screen:Quickshell.screens[0];dockHost:host;geometryStore:store;activeMode:"cleanup"}
 Modules.Power{id:power;screen:Quickshell.screens[0];dockHost:host}
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const a=find(c,n);if(a)return a;}return null;}
 function findFrame(i){if(!i)return null;if(i.managedTitleDragObjectName==="trashPositionDrag"&&typeof i.titleDragSnapshot==="function")return i;for(const c of i.children||[]){const a=findFrame(c);if(a)return a;}return null;}
 function check(ok,why){if(!ok){console.error("TRASH_POWER_TITLE_FAIL",phase,why);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function dockPose(){return JSON.stringify([trash.dockButtonItem.mapToItem(host,0,0),power.dockButtonItem.mapToItem(host,0,0)]);}
 function origin(w){return {x:w.anchors.left?w.margins.left:w.screen.width-w.width-w.margins.right,y:w.screen.height-w.height-w.margins.bottom};}
 function actual(w){return JSON.stringify([w.placementOwner.requestedPosition,origin(w)]);}
 function gesture(w,grip,snap){
    if(!check(!!snap,"real frozen geometry"))return false;
    const x=snap.left,y=snap.screenHeight-snap.bottom-snap.height,dx=x+44<=snap.areaX+snap.areaWidth-snap.width?44:-44,dy=y+24<=snap.areaY+snap.areaHeight-snap.height?24:-24;
    const target=Position.resolve({x:snap.areaX,y:snap.areaY,width:snap.areaWidth,height:snap.areaHeight},{width:snap.width,height:snap.height},{x:x+dx,y:y+dy});
    if(!check(target.ok,"owner target"))return false;
    expected={output:snap.output,x:Math.round(target.x),y:Math.round(target.y)};
    const before=actual(w),px=grip.width/2,py=grip.height/2;
    pointer.mousePress(grip,px,py,Qt.LeftButton,Qt.NoModifier,20);
    pointer.mouseMove(grip,px+dx/2,py+dy/2,20,Qt.LeftButton,Qt.NoModifier);
    pointer.mouseMove(grip,px+dx,py+dy,20,Qt.LeftButton,Qt.NoModifier);
    if(!check(actual(w)===before,"no move while held"))return false;
    pointer.mouseRelease(grip,px+dx,py+dy,Qt.LeftButton,Qt.NoModifier,20);
    return true;
 }
 function matches(w){const p=w.placementOwner,a=origin(w);return p.requestedPosition?.output===expected.output&&p.requestedPosition?.x===expected.x&&p.requestedPosition?.y===expected.y&&a.x===expected.x&&a.y===expected.y&&dockPose()===dockWitness;}
 function click(i,button=Qt.LeftButton){return i&&pointer.mouseClick(i,i.width/2,i.height/2,button,Qt.NoModifier,0);}
 Timer{interval:350;repeat:true;running:true;onTriggered:{
    if(++h.ticks>250){h.check(false,"timeout");return;}
    if(!trash.placementOwner.ready)return;
    const frame=h.findFrame(trash.contentItem),tg=h.find(frame,"trashPositionDrag"),pg=h.find(power.contentItem,"powerPositionDrag"),cube=h.find(frame,"managedHeaderCube");
    if(h.restore){
      const rec=store.document.records.trash;
      if(h.phase===0){if(!h.check(store.storageState==="ready"&&rec?.level==="medium"&&trash.placementOwner.positionLocked&&trash.placementOwner.dimensionLocked&&!trash.menuOpen&&!store.document.records.power&&!power.placementOwner.requestedPosition,"cold saved Trash, Power never silently persisted"))return;trash.menuOpen=true;h.phase++;return;}
      if(trash.width<=0||!trash.placementOwner.custom)return;
      const a=h.origin(trash);
      if(!h.check(a.x===rec.position.x&&a.y===rec.position.y,"actual reopened Trash pose"))return;
      console.info("TRASH_POWER_TITLE_RESTORE_PASS");Qt.quit();return;
    }
    if(h.phase===0){h.dockWitness=h.dockPose();trash.menuOpen=true;h.phase++;return;}
    if(h.phase===1){if(!tg?.visible||!trash.placementOwner.supported)return;if(!h.check(trash.requestSizeTick(33),"actual medium owner size"))return;h.phase++;return;}
    if(h.phase===2){if(!tg?.visible||!trash.placementOwner.supported)return;if(h.gesture(trash,tg,frame.titleDragSnapshot()))h.phase++;return;}
    if(h.phase===3){
      if(!h.check(h.matches(trash)&&trash.pendingAction===""&&!trash.burnWarning,"actual move leaves dock and destructive state untouched"))return;
      trash.busy=true;
      if(!h.check(!trash.placementOwner.supported&&trash.placementOwner.custom&&h.matches(trash)&&!tg.enabled,"pending receipt freezes movement, not existing pose"))return;
      trash.busy=false;
      if(!h.check(h.click(tg,Qt.RightButton),"actual reset"))return;h.phase++;return;}
    if(h.phase===4){if(!tg?.visible)return;if(!h.check(!trash.placementOwner.requestedPosition,"default")||!h.gesture(trash,tg,frame.titleDragSnapshot()))return;h.phase++;return;}
    if(h.phase===5){if(!h.check(h.matches(trash)&&h.click(cube,Qt.MiddleButton),"real Tesseract"))return;h.phase++;return;}
    if(h.phase===6){if(!h.check(frame.managedManagementOpen&&frame.requestLocks(true,true),"actual position/size locks"))return;h.phase++;return;}
    if(h.phase===7){if(!h.check(trash.placementOwner.positionLocked&&trash.placementOwner.dimensionLocked&&!trash.requestSizeTick(67)&&frame.requestGeometrySave(false),"explicit save, locked mutation refused"))return;h.phase++;return;}
    if(h.phase===8){if(store.storageState==="saving")return;if(!h.check(store.document.records.trash?.position.x===h.expected.x&&store.document.records.trash?.position.y===h.expected.y,"Trash acknowledged"))return;trash.menuOpen=false;power.toggleMenu(false);h.phase++;return;}
    if(h.phase===9){if(!pg?.visible||!pg.enabled)return;if(h.gesture(power,pg,pg.snapshotReader()))h.phase++;return;}
    if(h.phase===10){if(!h.check(h.matches(power)&&!power.confirmShutdown&&!power.confirmReboot,"Power actual title drag no destructive action"))return;
      power.confirmShutdown=true;
      if(!h.check(!power.placementOwner.supported&&power.placementOwner.custom&&h.matches(power)&&!pg.enabled,"confirmation hold not movement"))return;
      power.confirmShutdown=false;power.toggleMenu(false);power.toggleMenu(false);h.phase++;return;}
    if(h.phase===11){if(!pg?.visible)return;if(!h.check(h.matches(power)&&h.click(pg,Qt.RightButton),"Power session reopen exact and reset"))return;h.phase++;return;}
    if(h.phase===12){if(!h.check(!power.placementOwner.requestedPosition&&h.dockPose()===h.dockWitness&&!store.document.records.power,"Power default restored, no persistent writer"))return;
      console.info("TRASH_POWER_TITLE_NATIVE_PASS");Qt.quit();}
 }}
}
