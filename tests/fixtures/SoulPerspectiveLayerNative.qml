import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"
import "widgets/SoulPerspectiveLayerPolicy.js" as Perspective
import "widgets/SoulSnapGeometry.js" as Snap
ShellRoot {
 id:h;property int step:0;property int ticks:0;property string id0:"";property string stageId:"";property var stageOriginal:null;property var original:null;property var moved:null;property bool running:false;property bool capturing:false
 TestEvent{id:pointer}
 SoulW{id:w;screen:Quickshell.screens[0];menuOpen:true;WlrLayershell.keyboardFocus:WlrKeyboardFocus.Exclusive}
 function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const q=find(c,name);if(q)return q;}return null;}
 function get(name){return find(w.contentItem,name)}
 function check(ok,why){if(!ok){console.error("SOUL_PERSPECTIVE3D_FAIL layer",step,why);Qt.callLater(()=>Qt.exit(1))}return ok;}
 function reveal(i){const s=get("soulPerspectiveScroll");if(!s||!i)return !!i;let p=i,inside=false;while(p){if(p===s.contentItem){inside=true;break;}p=p.parent;}if(!inside)return true;const y=i.mapToItem(s.contentItem,0,0).y;s.contentY=Math.max(0,Math.min(s.contentHeight-s.height,y< s.contentY?y:y+i.height>s.contentY+s.height?y+i.height-s.height:s.contentY));const q=i.mapToItem(s,0,0);return q.y>=-1&&q.y+i.height<=s.height+1;}
    function click(i){return !!i&&i.visible&&reveal(i)&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
 function drag(i,dx,dy){const q=i.mapToItem(v,i.width/2,i.height/2);pointer.mousePress(v,q.x,q.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(v,q.x+dx,q.y+dy,40,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(v,q.x+dx,q.y+dy,Qt.LeftButton,Qt.NoModifier,0);}
 property var v:null
 Timer{interval:250;repeat:true;running:true;onTriggered:{
   if(h.running||h.capturing)return;h.running=true;try{
    if(++h.ticks>140){h.check(false,"timeout");return;}
    const a=w.artboardDraft,d=w.layoutDraft,archive=w.canvasArchive;h.v=h.get("soulWorkspaceViewport");if(!v||!w.layoutPreferences.loaded)return;
    if(Quickshell.env("SOUL_SNAP_PHASE")==="read"){
      if(step===0){if(!archive.busy&&archive.refresh())step=20;return;}
      if(step===20){if(archive.busy)return;if(!check(archive.entries.length===1&&archive.open(archive.entries[0].ref),"cold open"))return;step++;return;}
      if(step===21){if(archive.busy)return;const l=a.selectedLayer(a.selectedBoard);if(!check(l?.storageType==="perspective3d"&&l.visible&&l.opacity===40&&l.perspective3d.role==="box"&&Math.abs(l.perspective3d.x)+Math.abs(l.perspective3d.z)>1&&l.perspective3d.width>100&&a.layerList(a.selectedBoard).some(v=>v.id===l.perspective3d.stageId&&v.perspective3d.role==="stage")&&l.content.length===0,"cold typed layer and exact transform retained"))return;console.info("SOUL_PERSPECTIVE3D_PASS layer read");Qt.quit();return;}
    }
    if(step===0){a.resizeSelected(400);a.setLayerOpacity("layer-1",100);v.zoomCenter(.8);v.centerSelected();step++;return;}
    if(step===1){if(!check(click(get("soulRailTool_perspective")),"P pointer"))return;step++;return;}
    if(step===2){if(!get("soulPerspectiveLayerAdd"))return;if(!check(click(get("soulPerspectiveLayerAdd")),"Add real layer"))return;step++;return;}
    const l=a.selectedLayer(a.selectedBoard);
    if(step===3){if(!check(l.storageType==="perspective3d"&&l.content.length===0&&a.layerList(a.selectedBoard).length===3&&l.perspective3d.role==="box"&&d.snapGrid.mode===11&&d.paneOneActiveButton==="3:0"&&!a.canProtectAlpha(l),"actual selected typed layer and Operation"))return;id0=l.id;original=a.copy(l.perspective3d);stageId=original.stageId;stageOriginal=a.copy(a.layerList(a.selectedBoard).find(v=>v.id===stageId).perspective3d);if(!check(Perspective.geometry(original,stageOriginal,400,400).edges.length===12&&Perspective.geometry(stageOriginal,stageOriginal,400,400).ground.length===16&&!!get("soulPerspectiveLayerBounds_"+id0),"native wire and bounds"))return;capturing=true;v.grabToImage(i=>{if(!i.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/perspective-layer.png"))h.check(false,"actual canvas capture");h.capturing=false;h.drag(h.get("soulPerspectiveLayerMove_"+h.id0),24,16);h.step++;});return;}
    if(step===4){if(!check(l.perspective3d.x!==original.x&&l.perspective3d.z!==original.z&&a.layerList(a.selectedBoard).find(v=>v.id===stageId).perspective3d.x===stageOriginal.x,"actual owner move"))return;moved=a.copy(l.perspective3d);drag(get("soulPerspectiveLayerHandle_rb_"+id0),20,20);step++;return;}
    if(step===5){if(!check(l.perspective3d.width>moved.width,"actual object resize"))return;if(!check(a.undoEdit()&&Object.keys(moved).every(k=>a.selectedLayer(a.selectedBoard).perspective3d[k]===moved[k]),"one undo exact transform"))return;if(!check(a.redoEdit(),"redo"))return;step++;return;}
    if(step===6){if(!check(a.setLayerLocked(id0,true)&&!a.setPerspectiveLayer(a.selectedId,id0,l.perspective3d,original),"lock refuses object edit"))return;if(!check(a.setLayerLocked(id0,false)&&a.setLayerOpacity(id0,40),"opacity"))return;step++;return;}
    if(step===7){if(!check(Math.abs(get("soulPerspectiveLayerWire_"+id0).parent.opacity-.4)<.01&&a.setLayerVisible(id0,false)&&!a.deleteLayer(stageId)&&get("soulPerspectiveLayerWire_"+stageId).visible,"actual independent opacity and orphan delete refusal"))return;step++;return;}
    if(step===8){if(!check(!get("soulPerspectiveLayerWire_"+id0).visible&&a.setLayerVisible(id0,true)&&!a.beginStroke(10,10,"#ff0000",3,100,"pencil"),"visibility and nonpaintable"))return;if(!check(a.selectLayer(stageId),"select independent stage"))return;step=81;return;}
    if(step===81){drag(get("soulPerspectiveLayerMove_"+stageId),12,8);step=82;return;}
    if(step===82){if(!check(a.selectedLayer(a.selectedBoard).perspective3d.x>stageOriginal.x&&a.layerList(a.selectedBoard).find(v=>v.id===id0).perspective3d.width>100,"stage shared transform independent box dimension"))return;if(!check(a.selectLayer("layer-1")&&d.togglePaneButton(1,1),"select lower artwork and Pencil"))return;
        const b=a.selectedBoard,spec=a.classicPerspectiveSpec(),dir=Snap.perspectiveDirections(spec,a.boardWidth(b),a.boardHeight(b),[120,180])[0],p=v.screenAt(b.x+120,b.y+180),q=v.screenAt(b.x+120+dir[0]*54,b.y+180+dir[1]*54);
        pointer.mousePress(v,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(v,q.x,q.y,40,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(v,q.x,q.y,Qt.LeftButton,Qt.NoModifier,0);step=9;return;}
    if(step===9){const m=a.selectedLayer(a.selectedBoard).content[0];if(!check(m?.points?.length>=2,"actual Pencil pigment on lower artwork"))return;const start=m.points[0],end=m.points[m.points.length-1],ds=Snap.perspectiveDirections(a.classicPerspectiveSpec(),a.boardWidth(a.selectedBoard),a.boardHeight(a.selectedBoard),start);if(!check(ds.some(dir=>Math.abs((end[0]-start[0])*dir[1]-(end[1]-start[1])*dir[0])<1),"classic layer projected direction snap"))return;if(!check(a.selectLayer(id0),"select guide for cold archive"))return;a.setTimelapseEnabled(false);if(!check(archive.saveSelected(false),"save actual typed layer"))return;step++;return;}
    if(step===10){if(archive.busy)return;if(!check(a.selectedBoard.archiveRef,"archive committed"))return;console.info("SOUL_PERSPECTIVE3D_PASS layer write");Qt.quit();return;}
   }finally{h.running=false;}
 }}
}
