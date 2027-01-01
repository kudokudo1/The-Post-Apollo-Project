import QtQuick
import QtTest
import Quickshell
import "widgets"
import "widgets/notifications"
import "widgets/WidgetPositionPolicy.js" as Position
import "services/tesseract" as Spatial
ShellRoot {
 id:h
 readonly property bool restore:Quickshell.env("PA_SHARED_TITLE_PHASE")==="restore"
 readonly property var owners:[network,notifications]
 readonly property var ids:["network","notifications"]
 // Network now writes its actual canonical Compact size; "fixed" is read compatibility only.
 readonly property var levels:["compact","local-width-owner"]
 property int index:0
 property int phase:0
 property int ticks:0
 property var expected:null
 property string peers:""
 property int wifiCalls:0
 property int managerCalls:0
 TestEvent{id:pointer}
 Spatial.WidgetGeometryStore{id:store}
 QtObject{id:saved;property string name:"Fictional saved network";property bool known:true;property bool connected:false;property bool stateChanging:false;property real signalStrength:.74}
 QtObject{id:wire;property string name:"fictional-wired";property bool connected:true}
 QtObject{id:source
    property var wifiObservedDevice:({name:"fictional-wifi"});property var wifiObservedNetworks:[saved]
    property var wifiObservedActive:saved.connected?saved:null;property bool wifiObservedEnabled:true;property real observedWifiLinkMbps:144
    property var wiredObservedDevices:[wire];property bool ethernetSampleKnown:true;property string ethernetObservedName:"fictional-wired"
    property bool ethernetObservedConnected:true;property real ethernetObservedMbps:1000
    function requestConnectionManager(){h.managerCalls++;return true;}
    function requestWifiNetwork(row){if(row!==saved)return false;h.wifiCalls++;saved.connected=!saved.connected;return true;}
 }
 NetworkW{id:network;screen:Quickshell.screens[0];networkSource:source;geometryStore:store}
 NotificationsHubW{id:notifications;screen:Quickshell.screens[0];geometryStore:store}
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const a=find(c,n);if(a)return a;}return null;}
 function findFrame(i,n){if(!i)return null;if(i.managedTitleDragObjectName===n&&typeof i.titleDragSnapshot==="function")return i;for(const c of i.children||[]){const a=findFrame(c,n);if(a)return a;}return null;}
 function check(ok,why){if(!ok){console.error("NETWORK_NOTIFICATIONS_TITLE_FAIL",ids[index],phase,why);Qt.callLater(()=>Qt.exit(1));}return ok;}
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
 function origin(w){return {x:w.screen.width-w.width-w.margins.right,y:w.margins.top};}
 function matches(w){const p=w.placementOwner,a=origin(w);return p.requestedPosition?.output===expected.output&&p.requestedPosition?.x===expected.x&&p.requestedPosition?.y===expected.y&&a.x===expected.x&&a.y===expected.y;}
 Timer{interval:350;repeat:true;running:true;onTriggered:{
    if(++h.ticks>270){h.check(false,"timeout");return;}
    if(!notifications.widthSettingsReady||!h.owners.every(w=>w.placementOwner.ready))return;
    if(h.restore){
      if(!h.check(store.storageState==="ready"&&h.ids.every((id,i)=>{const w=h.owners[i],p=w.placementOwner,r=store.document.records[id];return !!r&&r.position&&p.storedLevel===h.levels[i]&&p.requestedPosition?.output===r.position.output&&p.left===r.position.x&&p.top===r.position.y&&p.positionLocked&&p.dimensionLocked&&!w.menuOpen;})&&network.sizeTick===0&&notifications.widthTick===33,"cold exact independent placements, Network Compact and own Notifications width"))return;
      console.info("NETWORK_NOTIFICATIONS_TITLE_RESTORE_PASS");Qt.quit();return;
    }
    const w=h.owners[h.index],p=w.placementOwner,name=h.ids[h.index]+"PositionDrag",frame=h.findFrame(w.contentItem,name);
    if(h.phase===0){h.peers=h.peerPose();w.menuOpen=true;h.phase++;return;}
    if(!frame)return;
    const grip=h.find(frame,name),cube=h.find(frame,"managedHeaderCube");
    if(h.phase===1){if(!grip?.visible||!p.supported)return;if(!h.check(grip.enabled&&grip.width>48,"actual heading grip"))return;if(h.gesture(w,frame,grip))h.phase++;return;}
    if(h.phase===2){
      if(!h.check(h.matches(w)&&h.peerPose()===h.peers,"owner moves only its own surface"))return;
      if(w===network){if(!h.check(h.wifiCalls===0&&h.managerCalls===0&&h.click(h.find(frame,"networkMode_ethernet"))&&w.selectedMode==="ethernet","title causes no network action; actual mode button still works"))return;h.phase=21;return;}
      const right=w.margins.right;
      if(!h.check(w.margins.top===w.panelTopMargin&&w.margins.bottom===w.panelBottomMargin&&w.requestWidthTick(0)&&w.margins.right===right&&w.requestWidthTick(33)&&w.margins.right===right,"full-height alignment and existing width owner anchor"))return;h.phase=24;return;}
    if(h.phase===21){
      const status=h.find(frame,"networkModeStatus")?.face;
      if(!h.check(status&&status.automaticSelectionAdmitted&&frame.documentSelectionOwner?.automaticScope,"actual status glyph uses existing document reader"))return;
      const x1=0,x2=Math.min(status.width-1,status.contentWidth+1),y=status.height/2;
      pointer.mousePress(status,x1,y,Qt.LeftButton,Qt.NoModifier,30);
      pointer.mouseMove(status,x2,y,30,Qt.LeftButton,Qt.NoModifier);
      pointer.mouseRelease(status,x2,y,Qt.LeftButton,Qt.NoModifier,30);
      h.phase=22;return;}
    if(h.phase===22){
      if(!h.check(frame.documentSelectionOwner.selectedText.includes("fictional-wired")&&h.matches(w),"real body text drag selected exact status without moving title or invoking network commands: "+frame.documentSelectionOwner.selectedText))return;
      frame.documentSelectionOwner.clear();
      if(!h.check(h.click(h.find(frame,"networkMode_wifi"))&&w.selectedMode==="wifi","normal native mode pointer stays independent"))return;h.phase=23;return;}
    if(h.phase===23){if(!h.check(h.click(h.find(frame,"networkDeviceAction_0"))&&h.wifiCalls===1&&saved.connected&&h.matches(w),"normal device control routes only explicit mock request"))return;h.phase=24;return;}
    if(h.phase===24){if(!h.check(h.matches(w)&&h.click(grip,Qt.RightButton),"exact native placement and actual right reset"))return;h.phase=3;return;}
    if(h.phase===3){if(!grip?.visible)return;if(!h.check(!p.requestedPosition&&p.left===p.defaultOrigin.x&&p.top===p.defaultOrigin.y,"default pose restored"))return;if(h.gesture(w,frame,grip))h.phase++;return;}
    if(h.phase===4){if(!h.check(h.matches(w)&&h.click(cube,Qt.MiddleButton),"actual Tesseract control"))return;h.phase++;return;}
    if(h.phase===5){if(!h.check(frame.managedManagementOpen&&!grip.enabled&&frame.requestLocks(true,true),"management and real locks"))return;h.phase++;return;}
    if(h.phase===6){
      if(!h.check(p.positionLocked&&p.dimensionLocked&&!p.request(p.outputScreen.name,0,0)&&(w===network?!w.requestSizeTick(25):!w.requestWidthTick(67))&&store.storageState!=="saving","locks block owner writes"))return;
      if(!h.check(frame.persistenceAvailable&&frame.requestGeometrySave(false),"explicit save"))return;h.phase++;return;}
    if(h.phase===7){if(store.storageState==="saving")return;
      const rec=store.document.records[h.ids[h.index]];
      if(!h.check(store.storageState==="ready"&&rec?.positionLocked&&rec.dimensionLocked&&rec.level===h.levels[h.index]&&rec.position.x===h.expected.x&&rec.position.y===h.expected.y&&h.peerPose()===h.peers,"per-owner disk acknowledgement"))return;
      w.menuOpen=false;h.index++;h.phase=0;
      if(h.index===h.owners.length){console.info("NETWORK_NOTIFICATIONS_TITLE_NATIVE_PASS");Qt.quit();}
    }
 }}
}
