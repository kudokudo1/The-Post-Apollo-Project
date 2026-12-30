import QtQuick
import QtTest
import Quickshell
import "widgets"
import "services/tesseract" as Spatial
ShellRoot {
 id:h
 readonly property bool restore:Quickshell.env("PA_SOUL_TITLE_PHASE")==="restore"
 property int step:0
 property int ticks:0
 property var before:null
 property var otherBefore:null
 property string cameraBefore:""
 TestEvent{id:pointer}
 Spatial.WidgetGeometryStore{id:store}
 Spatial.SpatialWidgetRegistry{id:registry}
 Spatial.SpatialRequestRouter{id:router;registry:registry}
 ProjectorW{id:projector;screen:Quickshell.screens[0];geometryStore:store;spatialRouter:router;widgetRegistry:registry;dockCenterX:166
  Spatial.SpatialWidgetRegistration{registry:registry;owner:projector;widgetId:"projector";displayName:"PROJECTOR"}}
 SoulW{id:soul;screen:Quickshell.screens[0];geometryStore:store;spatialRouter:router
  Spatial.SpatialWidgetRegistration{registry:registry;owner:soul;widgetId:"soul";displayName:"SOUL"}}
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const a=find(c,n);if(a)return a;}return null;}
 function get(n){return find(soul.contentItem,n);}
 function check(ok,msg){if(!ok){console.error("SOUL_TITLE_FAIL",msg);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i,button=Qt.LeftButton){return i&&pointer.mouseClick(i,i.width/2,i.height/2,button,Qt.NoModifier,0);}
 function drag(i){pointer.mousePress(i,120,i.height/2,Qt.LeftButton,Qt.NoModifier,20);pointer.mouseMove(i,80,i.height/2-12,20,Qt.LeftButton,Qt.NoModifier);pointer.mouseMove(i,40,i.height/2-25,20,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(i,40,i.height/2-25,Qt.LeftButton,Qt.NoModifier,20);}
 function pose(w){return JSON.stringify([w.positionLeft,w.positionBottom,w.implicitWidth,w.implicitHeight,w.requestedPosition]);}
 Timer{interval:300;repeat:true;running:true;onTriggered:{
  if(++h.ticks>100){h.check(false,"timeout "+h.step);return;}
  if(!soul.geometryReady||!projector.geometryReady)return;
  if(h.restore){if(!h.check(!soul.menuOpen&&soul.sizeTick===33&&soul.requestedPosition?.x===453&&soul.requestedPosition?.y===165&&soul.positionLeft===453&&soul.positionBottom===105&&!store.document.records.prism,"cold exact own position, no neighbor record"))return;console.info("SOUL_TITLE_RESTORE_PASS");Qt.quit();return;}
  if(h.step===0){projector.menuOpen=true;soul.menuOpen=true;h.step++;return;}
  if(h.step===5){soul.toggle();if(!h.check(soul.menuOpen&&h.pose(soul)===h.before,"session dock reopen retains title pose"))return;h.step++;return;}
  const title=h.get("soulPositionDrag"),frame=h.get("soulWidgetFrame"),cube=h.get("managedHeaderCube"),view=h.get("soulWorkspaceViewport");
  if(!title||!title.visible||!view)return;
  if(h.step===1){if(!h.check(registry.ownerFor("soul")===soul&&registry.ownerFor("projector")===projector&&title.enabled&&title.width>150&&router.request("soul","move",{output:soul.screen.name,x:-100,y:-100}).accepted&&soul.positionLeft===0&&soul.requestedPosition.y===85,"own move clamp and title available"))return;h.step++;return;}
  if(h.step===2){if(!h.check(h.click(title,Qt.RightButton),"title reset pointer"))return;h.step++;return;}
  if(h.step===3){if(!h.check(!soul.requestedPosition,"right title reset independent"))return;h.before=soul.positionDragSnapshot();h.otherBefore=h.pose(projector);h.cameraBefore=JSON.stringify([view.contentX,view.contentY,soul.artboardDraft.boards]);h.drag(title);h.step++;return;}
  if(h.step===4){if(!h.check(soul.requestedPosition?.x===h.before.left-80&&soul.requestedPosition?.y===h.before.screenHeight-h.before.bottom-h.before.height-25&&h.pose(projector)===h.otherBefore&&JSON.stringify([view.contentX,view.contentY,soul.artboardDraft.boards])===h.cameraBefore,"actual title drag moved only Soul surface not canvas "+JSON.stringify(soul.requestedPosition)))return;h.before=h.pose(soul);soul.requestClose();h.step++;return;}
  if(h.step===6){if(!h.check(h.click(cube,Qt.MiddleButton),"actual Tesseract open"))return;h.step++;return;}
  if(h.step===7){if(!h.check(soul.tesseractOpen&&frame.persistenceAvailable&&frame.requestGeometrySave(false),"explicit shared Save Geometry"))return;h.step++;return;}
  if(h.step===8){if(store.storageState==="saving")return;if(!h.check(store.storageState==="ready"&&store.document.records.soul.position.x===453&&store.document.records.soul.position.y===165&&!store.document.records.prism&&h.pose(projector)===h.otherBefore,"actual disk acknowledgement independent record"))return;console.info("SOUL_TITLE_NATIVE_PASS");Qt.quit();}
 }}
}
