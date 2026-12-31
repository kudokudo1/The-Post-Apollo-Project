import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"
import "widgets/SoulPerspectiveLayerPolicy.js" as Perspective
ShellRoot {
 id:h;property int step:0;property int ticks:0;property string boxId:"";property string stageId:"";property string planeId:"";property string box2Id:"";property bool busy:false
 TestEvent{id:pointer}
 SoulW{id:w;screen:Quickshell.screens[0];menuOpen:true;WlrLayershell.keyboardFocus:WlrKeyboardFocus.Exclusive;TestEvent{id:keys}}
 function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const q=find(c,name);if(q)return q;}return null;}
 function get(name){return find(w.contentItem,name)}
 function check(ok,why){if(!ok){console.error("SOUL_PERSPECTIVE3D_FAIL editor",step,why);busy=true;Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return !!i&&i.visible&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
 function field(name){const input=get("soulPerspectiveField_"+name),scroll=get("soulPerspectiveLayerControlsScroll");if(!input||!scroll)return null;const top=input.mapToItem(scroll.contentItem,0,0).y;scroll.contentY=Math.max(0,Math.min(scroll.contentHeight-scroll.height,top-12));return input;}
 function edit(name,digits){const input=field(name);if(!input)return false;const scroll=get("soulPerspectiveLayerControlsScroll"),point=input.mapToItem(scroll,0,0);if(!check(point.y>=0&&point.y+input.height<=scroll.height+1,"actual field in viewport "+name))return false;if(!click(input))return false;input.selectAll();for(const c of String(digits))keys.keyClick(Qt.Key_0+Number(c),Qt.NoModifier,0);keys.keyClick(Qt.Key_Return,Qt.NoModifier,0);return true;}
 function capture(item,name,next){busy=true;item.grabToImage(i=>{if(!i.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"))h.check(false,"native capture");else{busy=false;step=next;}})}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
  if(h.busy)return;if(++h.ticks>160){h.check(false,"timeout");return;}
  const a=w.artboardDraft,d=w.layoutDraft,v=get("soulWorkspaceViewport"),archive=w.canvasArchive;if(!v||!w.layoutPreferences.loaded)return;
  if(Quickshell.env("SOUL_SNAP_PHASE")==="read"){
    if(step===0){if(!archive.busy&&archive.refresh())step=20;return;}
    if(step===20){if(archive.busy)return;if(!check(archive.entries.length===1&&archive.open(archive.entries[0].ref),"cold archive open"))return;step++;return;}
    if(step===21){if(archive.busy)return;const ls=a.layerList(a.selectedBoard),stage=ls.find(l=>l.perspective3d?.role==="stage"),box=ls.find(l=>l.perspective3d?.role==="box"&&l.perspective3d?.width===180),plane=ls.find(l=>l.perspective3d?.role==="plane");if(!check(stage?.perspective3d.pitch===-22&&stage.perspective3d.yaw===60&&stage.perspective3d.divX===11&&box?.perspective3d.height===120&&plane?.perspective3d.stageId===stage.id&&ls.filter(l=>l.perspective3d?.role==="box").length===2&&!a.perspectiveEditing,"exact all typed scene edits cold, editor transient"))return;console.info("SOUL_PERSPECTIVE3D_PASS editor read");Qt.quit();return;}
  }
  const l=a.selectedLayer(a.selectedBoard);
  if(step===0){a.resizeSelected(400);a.setLayerOpacity("layer-1",100);d.setExtent("left-inner",220);d.setExtent("right-inner",220);d.setPaneExtent(2,420);d.setPaneExtent(6,360);v.zoomCenter(.75);v.centerSelected();if(!check(a.addPerspectiveLayer(),"actual scene seed"))return;boxId=a.selectedLayer(a.selectedBoard).id;stageId=a.selectedLayer(a.selectedBoard).perspective3d.stageId;step++;return;}
  if(step===1){const gear=get("soulLayerGear_"+boxId);if(!gear)return;if(!check(click(gear),"actual layer gear"))return;step++;return;}
  if(step===2){const ctrl=get("soulPerspectiveLayerControls");if(!ctrl)return;if(!check(a.perspectiveEditing&&d.paneOneActiveButton==="3:0"&&get("soulPerspectiveLayerWire_"+boxId).parent.showAxes&&!get("soulLayerGear_"+boxId).settingsMenu.visible,"in-canvas edit mode, no popup, live XYZ axes"))return;if(!edit("width",180))return;step++;return;}
  if(step===3){if(!check(a.selectedLayer(a.selectedBoard).perspective3d.width===180,"actual numeric X width"))return;if(!edit("height",120))return;step++;return;}
  if(step===4){if(!check(a.selectedLayer(a.selectedBoard).perspective3d.height===120,"actual numeric Y height and own box"))return;const camera=get("soulPaneOneSection_4_button_9");if(!check(camera&&click(camera),"actual dedicated Camera above pointer"))return;step=41;return;}
  if(step===41){const input=get("soulCameraField_yaw"),ctrl=get("soulPerspectiveCameraControls");if(!input||!ctrl)return;if(!check(!get("soulPerspectiveLayerControls")&&click(input),"Camera Toolbox replaces object dimensions"))return;input.selectAll();keys.keyClick(Qt.Key_6,Qt.NoModifier,0);keys.keyClick(Qt.Key_0,Qt.NoModifier,0);keys.keyClick(Qt.Key_Return,Qt.NoModifier,0);step=5;return;}
  if(step===5){if(!check(a.perspectiveStage().perspective3d.yaw===60&&a.selectedLayer(a.selectedBoard).perspective3d.width===180,"shared camera actual owner, box independent"))return;const row=get("soulLayerEntry_"+stageId);if(!check(row&&pointer.mouseDoubleClickSequence(row,row.width/2,row.height/2,Qt.LeftButton,Qt.NoModifier,0),"actual stage double click"))return;step++;return;}
  if(step===6){if(!check(a.perspectiveEditing&&a.selectedLayer(a.selectedBoard).id===stageId&&a.selectedLayer(a.selectedBoard).perspective3d.role==="stage"&&get("soulPerspectiveFieldLabel_divX").text==="X SIDE"&&get("soulPerspectiveFieldLabel_divZ").text==="Y SIDE","normal P6 stage exact target and plane-local side labels"))return;if(!edit("divX",11))return;step++;return;}
  if(step===7){if(!check(a.perspectiveStage().perspective3d.divX===11&&Perspective.geometry(a.perspectiveStage().perspective3d,a.perspectiveStage().perspective3d,400,400).ground.length===19,"stage X Side changes actual projected subdivision count"))return;get("soulPerspectiveLayerControlsScroll").contentY=0;step++;return;}
  if(step===8){if(!check(click(get("soulPerspectiveAddPlane")),"actual Add Plane"))return;step++;return;}
  if(step===9){const l=a.selectedLayer(a.selectedBoard);if(!check(l.perspective3d.role==="plane"&&l.perspective3d.stageId===stageId&&get("soulPerspectiveLayerWire_"+l.id),"separate plane row and real geometry"))return;planeId=l.id;if(!edit("divZ",9))return;step++;return;}
  if(step===10){if(!check(a.selectedLayer(a.selectedBoard).perspective3d.divZ===9&&a.perspectiveStage().perspective3d.divZ===6,"independent plane divisions"))return;get("soulPerspectiveLayerControlsScroll").contentY=0;step++;return;}
  if(step===11){if(!check(click(get("soulPerspectiveAddBox")),"actual Add Box"))return;step++;return;}
  if(step===12){const l=a.selectedLayer(a.selectedBoard);if(!check(l.perspective3d.role==="box"&&l.perspective3d.stageId===stageId&&l.id!==boxId&&l.perspective3d.width===100,"independent new box"))return;box2Id=l.id;if(!check(a.undoEdit()&&!a.layerList(a.selectedBoard).some(v=>v.id===box2Id)&&a.redoEdit()&&a.layerList(a.selectedBoard).some(v=>v.id===box2Id),"primitive undo redo exact"))return;step=121;return;}
  if(step===121){if(!check(get("soulPerspectiveLayerWire_"+box2Id)?.available&&get("soulPerspectiveLayerWire_"+box2Id)?.visible,"actual live canvas after undo/redo"))return;capture(get("soulWidgetFrame"),"perspective-editor",13);return;}
  if(step===13){get("soulPerspectiveLayerControlsScroll").contentY=0;step++;return;}
  if(step===14){if(!check(click(get("soulPerspectiveSceneDone"))&&!a.perspectiveEditing,"done exits in-place context"))return;a.setTimelapseEnabled(false);if(!check(archive.saveSelected(false),"save actual scene"))return;step++;return;}
  if(step===15){if(archive.busy)return;if(!check(a.selectedBoard.archiveRef,"archive actual scene persisted"))return;console.info("SOUL_PERSPECTIVE3D_PASS editor write");Qt.quit();}
 }}
}
