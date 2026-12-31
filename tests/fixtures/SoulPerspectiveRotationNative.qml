import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"
import "widgets/SoulPerspectiveLayerPolicy.js" as Perspective
import "widgets/SoulSnapGeometry.js" as Snap
ShellRoot {
 id:h;property int step:0;property int ticks:0;property string boxId:"";property string stageId:"";property string planeId:"";property bool busy:false;property bool running:false;property var oldGeometry:null;property var oldStage:null
 TestEvent{id:pointer}
 SoulW{id:w;screen:Quickshell.screens[0];menuOpen:true;WlrLayershell.keyboardFocus:WlrKeyboardFocus.Exclusive;TestEvent{id:keys}}
 function find(item,name){if(!item)return null;if(item.objectName===name&&item.visible)return item;for(const c of item.children||[]){const q=find(c,name);if(q)return q;}return null;}
 function get(name){return find(w.contentItem,name)}
 function check(ok,why){if(!ok){console.error("SOUL_PERSPECTIVE3D_FAIL rotation",step,why);busy=true;Qt.callLater(()=>Qt.exit(1));}return ok;}
 function reveal(i,s){if(!i||!s)return false;const y=i.mapToItem(s.contentItem,0,0).y;s.contentY=Math.max(0,Math.min(s.contentHeight-s.height,y-12));const p=i.mapToItem(s,0,0);return p.y>=-1&&p.y+i.height<=s.height+1}
 function click(i){return !!i&&i.visible&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
 function edit(name,digits){const input=get("soulPerspectiveField_"+name),scroll=get("soulPerspectiveLayerControlsScroll");if(!check(reveal(input,scroll),"visible numeric field "+name))return false;if(!click(input)||!check(input.activeFocus,"actual field focused "+name))return false;input.selectAll();for(const c of String(digits))keys.keyClick(Qt.Key_0+Number(c),Qt.NoModifier,0);keys.keyClick(Qt.Key_Return,Qt.NoModifier,0);return true;}
 function capture(item,name,next){busy=true;item.grabToImage(i=>{if(!i.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"))h.check(false,"native capture");else{busy=false;step=next;}})}
 Timer{interval:230;repeat:true;running:true;onTriggered:{
    if(h.busy||h.running)return;h.running=true;try{if(++ticks>180){check(false,"timeout");return}
    const a=w.artboardDraft,d=w.layoutDraft,v=get("soulWorkspaceViewport"),archive=w.canvasArchive;if(!v||!w.layoutPreferences.loaded)return;
    if(Quickshell.env("SOUL_SNAP_PHASE")==="read"){
      if(step===0){if(!archive.busy&&archive.refresh())step=20;return}
      if(step===20){if(archive.busy)return;if(!check(archive.entries.length===1&&archive.open(archive.entries[0].ref),"cold open"))return;step++;return}
      if(step===21){if(archive.busy)return;const b=a.selectedBoard,l=a.classicPerspectiveTarget(b),box=a.layerList(b).find(l=>l.perspective3d?.role==="box");if(!check(l?.perspective3d?.role==="plane"&&l.perspective3d.rotationX===35&&l.perspective3d.rotationY===24&&l.perspective3d.rotationZ===0&&b.classicPerspectiveTargetId===l.id&&box?.perspective3d.rotationZ===15&&a.selectedLayer(b).id==="layer-1"&&a.selectedLayer(b).content[0]?.points.length>=2,"exact cold rotated objects, target, pigment"))return;console.info("SOUL_PERSPECTIVE3D_PASS rotation read");Qt.quit();return}
    }
    if(step===0){a.resizeSelected(400);d.setExtent("left-inner",220);d.setExtent("right-inner",220);d.setPaneExtent(2,700);d.setPaneExtent(6,360);v.zoomCenter(.8);v.centerSelected();if(!check(a.addPerspectiveLayer(),"seed actual scene"))return;boxId=a.selectedLayer(a.selectedBoard).id;stageId=a.perspectiveStage().id;oldStage=a.copy(a.perspectiveStage().perspective3d);step++;return}
    if(step===1){const gear=get("soulLayerGear_"+boxId);if(!gear)return;if(!check(click(gear),"P6 gear actual edit context"))return;step++;return}
    if(step===2){if(!get("soulPerspectiveLayerControls"))return;if(!edit("rotationZ",15))return;step++;return}
    if(step===3){if(!check(a.selectedLayer(a.selectedBoard).perspective3d.rotationZ===15&&JSON.stringify(a.perspectiveStage().perspective3d)===JSON.stringify(oldStage),"independent actual box rotation"))return;v.forceActiveFocus();const scroll=get("soulPerspectiveLayerControlsScroll");scroll.contentY=0;step++;return}
    if(step===4){const b=get("soulPerspectiveAddPlane");if(!check(reveal(b,get("soulPerspectiveLayerControlsScroll"))&&click(b),"same existing P2 add plane"))return;step++;return}
    if(step===5){const l=a.selectedLayer(a.selectedBoard);if(!check(l?.perspective3d?.role==="plane","actual plane added, selected"))return;planeId=l.id;oldGeometry=Perspective.geometry(l.perspective3d,oldStage,400,400);capture(get("soulPerspectiveLayerWire_"+planeId),"plane-before",6);return}
    if(step===6){if(!check(a.selectedLayer(a.selectedBoard).id===planeId,"plane still selected before rotate"))return;if(!edit("rotationX",35))return;step++;return}
    if(step===7){if(!check(a.selectedLayer(a.selectedBoard).id===planeId&&a.selectedLayer(a.selectedBoard).perspective3d.rotationX===35,"plane X pointer exact"))return;v.forceActiveFocus();if(!edit("rotationY",24))return;step++;return}
    if(step===8){const l=a.selectedLayer(a.selectedBoard),g=Perspective.geometry(l.perspective3d,oldStage,400,400);if(!check(!!g&&l.perspective3d.rotationX===35&&l.perspective3d.rotationY===24&&JSON.stringify(g.ground)!==JSON.stringify(oldGeometry.ground)&&JSON.stringify(a.perspectiveStage().perspective3d)===JSON.stringify(oldStage),"true tilted ramp, camera unchanged"))return;if(!check(a.undoEdit()&&a.selectedLayer(a.selectedBoard).perspective3d.rotationY===0&&a.redoEdit()&&a.selectedLayer(a.selectedBoard).perspective3d.rotationY===24,"actual undo/redo independent object pose"))return;capture(get("soulPerspectiveLayerWire_"+planeId),"plane-tilted",9);return}
    if(step===9){v.forceActiveFocus();const button=get("soulPerspectiveUseSnapTarget");if(!check(reveal(button,get("soulPerspectiveLayerControlsScroll"))&&click(button)&&d.snapGrid.mode===11&&a.selectedBoard.classicPerspectiveTargetId===planeId,"actual P2 explicit snap target pointer"))return;if(!check(a.selectLayer("layer-1")&&d.togglePaneButton(1,1),"actual artwork selection and pencil"))return;step++;return}
    if(step===10){const b=a.selectedBoard,spec=a.classicPerspectiveSpec(),point=[120,180],dirs=Snap.perspectiveDirections(spec,400,400,point);if(!check(a.classicPerspectiveTarget(b)?.id===planeId&&dirs.length===2,"keep only rotated plane tangent directions after artwork selection"))return;const p=v.screenAt(b.x+point[0],b.y+point[1]),q=v.screenAt(b.x+point[0]+dirs[0][0]*54+3,b.y+point[1]+dirs[0][1]*54-2);pointer.mousePress(v,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(v,q.x,q.y,40,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(v,q.x,q.y,Qt.LeftButton,Qt.NoModifier,0);step++;return}
    if(step===11){const m=a.selectedLayer(a.selectedBoard).content[0];if(!check(m?.points.length>=2,"actual artwork pigment"))return;const s=m.points[0],end=m.points[m.points.length-1],dirs=Snap.perspectiveDirections(a.classicPerspectiveSpec(),400,400,s);if(!check(dirs.some(dir=>Math.abs((end[0]-s[0])*dir[1]-(end[1]-s[1])*dir[0])<1),"actual stroke projected onto rotated local direction"))return;if(!check(a.setLayerVisible(planeId,false)&&a.classicPerspectiveSpec()===null&&a.setLayerVisible(planeId,true)&&a.classicPerspectiveTarget().id===planeId,"hidden target refuses, no accidental retarget"))return;capture(get("soulWidgetFrame"),"ramp-and-local-snap",12);return}
    if(step===12){if(!check(click(get("soulRailTool_perspective")),"actual P menu open with artwork selected"))return;step=121;return}
    if(step===121){const combo=get("soulPerspectiveClassicTarget");if(!combo)return;if(!check(reveal(combo,get("soulPerspectiveScroll"))&&click(combo),"real classic target menu chooser"))return;step=122;return}
    if(step===122){const combo=get("soulPerspectiveClassicTarget"),option=find(combo.popup.contentItem,"soulPerspectiveClassicTargetOption_2");if(!check(combo.popup.opened&&click(option),"actual Stage target item pointer"))return;step=123;return}
    if(step===123){const combo=get("soulPerspectiveClassicTarget");if(!check(a.classicPerspectiveTarget().id===stageId&&a.selectedLayer(a.selectedBoard).id==="layer-1"&&click(combo),"choose another target without changing paint layer"))return;step=124;return}
    if(step===124){const combo=get("soulPerspectiveClassicTarget"),option=find(combo.popup.contentItem,"soulPerspectiveClassicTargetOption_4");if(!check(combo.popup.opened&&click(option),"actual rotated plane target item pointer"))return;step=125;return}
    if(step===125){if(!check(a.classicPerspectiveTarget().id===planeId&&click(get("soulPerspectiveBack")),"actual target restored, P close"))return;step=126;return}
    if(step===126){a.setTimelapseEnabled(false);if(!check(archive.saveSelected(false),"save actual rotated scene"))return;step++;return}
    if(step===127){if(archive.busy)return;if(!check(a.selectedBoard.archiveRef,"archive receipt"))return;console.info("SOUL_PERSPECTIVE3D_PASS rotation write");Qt.quit()}
 }finally{h.running=false;} }}
}
