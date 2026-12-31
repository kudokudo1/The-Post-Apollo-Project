import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "modules"
import "widgets"
ShellRoot{
 id:h
 property int step:0
 property int ticks:0
 property bool waiting:false
 property var camera1:null
 property var camera2:null
 property var originalBoard:null
 TestEvent{id:pointer}
 PanelWindow{
  screen:Quickshell.screens[0];anchors{bottom:true;right:true}
  implicitWidth:70;implicitHeight:70;color:"transparent"
  SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}
 }
 SoulW{id:window;screen:Quickshell.screens[0]}
 function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const m=find(c,name);if(m)return m;}return null;}
 function get(name){return find(window.contentItem,name);}
 function require(ok,label){if(!ok){console.error("SOUL_TABS_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(item,x,y){return item&&pointer.mouseClick(item,x??item.width/2,y??item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function tab(id){const list=get("soulArtboardTabList");if(!list)return false;list.reveal(id);return click(get("soulArtboardTab_"+id));}
 function enter(id,value){const input=get("soulArtboardInput_"+id),apply=get("soulArtboardApply_"+id);if(!input||!apply)return false;click(input);input.forceActiveFocus();input.remove(0,input.length);input.insert(0,String(value));return input.acceptableInput&&click(apply);}
 function camera(){const d=window.artboardDraft;return {x:d.cameraX,y:d.cameraY,z:d.zoom};}
 function same(a,b){return Math.abs(a.x-b.x)<1&&Math.abs(a.y-b.y)<1&&a.z===b.z;}
 function snapshot(item,name){h.waiting=true;item.grabToImage(img=>{if(!h.require(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;h.waiting=false;h.step++;});}
 Timer{
  interval:270;repeat:true;running:true
  onTriggered:{
   if(++h.ticks>180){h.require(false,"timeout "+h.step);return;}
   if(h.waiting||!dock.buttonItem.alternateArtworkReady)return;
   if(h.step===0){if(h.click(dock.buttonItem))h.step++;return;}
   const work=h.get("soulWorkspace"),d=window.artboardDraft,view=h.get("soulWorkspaceViewport"),list=h.get("soulArtboardTabList"),bar=h.get("soulArtboardTabs");
   if(!work||!view||!list)return;
   if(h.step===1){const central=h.get("soulCentralWorkspace"),left=h.get("soulRail_left-inner"),right=h.get("soulRail_right-inner"),area=h.get("soulWorkspaceViewportArea"),a=h.get("soulArtboardTab_square-1");
      if(!h.require(a&&a.labelText==="Canvas 1"&&a.selected&&list.count===1&&bar.width===central.width&&bar.mapToItem(work,0,0).x>=left.x+left.width&&bar.mapToItem(work,bar.width,0).x<=right.x&&area.y>=bar.height,"central-only top strip, actual stable tab and no rails overlap"))return;
      if(h.click(h.get("soulRailTool_artboard")))h.step++;return;}
   if(h.step===2){if(h.enter("world-width",20000)&&h.enter("world-height",20000)&&h.enter("pan-x",1500)&&h.enter("pan-y",1700))h.step++;return;}
   if(h.step===3){pointer.mouseWheel(view,view.width*.8,view.height*.65,Qt.NoButton,Qt.ControlModifier,0,120,0);h.step++;return;}
   if(h.step===4){if(!h.require(d.zoom>1&&d.cameraX>1400&&d.cameraY>1600,"Square 1 actual distinct camera"))return;
      h.camera1=h.camera();h.originalBoard=JSON.parse(JSON.stringify(d.board("square-1")));if(h.click(h.get("soulArtboardNew")))h.step++;return;}
   if(h.step===5){if(!h.require(d.selectedId==="square-2"&&list.count===2&&h.get("soulArtboardTab_square-2").selected&&d.zoom===1&&h.get("soulArtboardGrip_square-2")&&!h.get("soulArtboardGrip_square-1"),"new separate visible home and camera"))return;
      if(h.enter("pan-x",3500)&&h.enter("pan-y",3700))h.step++;return;}
   if(h.step===6){pointer.mouseWheel(view,view.width*.8,view.height*.65,Qt.NoButton,Qt.ControlModifier,0,-120,0);h.step++;return;}
   if(h.step===7){if(!h.require(d.zoom<1&&d.cameraX>3000&&d.cameraY>3000,"Square 2 distinct camera"))return;h.camera2=h.camera();if(h.tab("square-1"))h.step++;return;}
   if(h.step===8){if(!h.require(d.selectedId==="square-1"&&h.same(h.camera(),h.camera1)&&h.get("soulArtboardTab_square-1").selected&&!h.get("soulArtboardGrip_square-2")&&JSON.stringify(d.board("square-1"))===JSON.stringify(h.originalBoard),"actual click restores independent Square 1 camera and no other artboard paint"))return; if(h.tab("square-2"))h.step++;return;}
   if(h.step===9){if(!h.require(d.selectedId==="square-2"&&h.same(h.camera(),h.camera2)&&h.get("soulArtboardTab_square-2").selected,"actual click restores independent Square 2 camera"))return;
      if(h.click(h.get("soulArtboardTabClose_square-2")))h.step=91;return;}
   if(h.step===91){if(!h.require(d.selectedId==="square-1"&&h.same(h.camera(),h.camera1)&&list.count===1&&d.closedIds.includes("square-2")&&!!d.board("square-2")&&!h.get("soulArtboardTab_square-2"),"actual X closes active and selects surviving camera"))return;if(h.click(h.get("soulArtboardReopen_square-2")))h.step=92;return;}
   if(h.step===92){if(!h.require(d.selectedId==="square-2"&&h.same(h.camera(),h.camera2)&&list.count===2,"actual manager reopens exact saved tab/camera"))return;if(h.click(h.get("soulArtboardTabClose_square-1")))h.step=93;return;}
   if(h.step===93){if(!h.require(d.selectedId==="square-2"&&h.same(h.camera(),h.camera2)&&d.closedIds.includes("square-1")&&list.count===1,"inactive tab close does not change selected camera"))return;if(h.click(h.get("soulArtboardTabClose_square-2")))h.step=94;return;}
   if(h.step===94){if(!h.require(d.selectedId===""&&list.count===0&&d.boardIds.length===2,"all closed, no ghost tab, documents retained"))return;if(h.click(h.get("soulArtboardReopen_square-1")))h.step=95;return;}
   if(h.step===95){if(!h.require(d.selectedId==="square-1"&&h.same(h.camera(),h.camera1)&&list.count===1,"reopen from zero exact camera"))return;if(h.click(h.get("soulArtboardReopen_square-2")))h.step=10;return;}
   if(h.step===10){if(d.boardIds.length<18){if(!h.require(h.click(h.get("soulArtboardNew")),"native create many tabs"))return;return;}h.step++;return;}
   if(h.step===11){const tab=h.get("soulArtboardTab_square-18"),scroll=h.get("soulArtboardTabScrollbar");if(!h.require(list.count===18&&list.contentWidth>list.width&&scroll.visible&&tab&&tab.selected&&tab.mapToItem(list,0,0).x>=-1&&tab.mapToItem(list,tab.width,0).x<=list.width+1,"overflow native tabs scrollbar and selected revealed"))return;h.snapshot(h.get("soulWidgetFrame"),"soul-artboard-tabs");return;}
   if(h.step===12){if(h.tab("square-1"))h.step++;return;}
   if(h.step===13){if(!h.require(h.same(h.camera(),h.camera1)&&h.get("soulArtboardTab_square-1").selected,"old camera survived 16 new tabs"))return;
      const b=h.get("soulArtboardDelete");if(b?.available&&pointer.mouseClick(b,b.width/2,b.height/2,Qt.RightButton,Qt.NoModifier,0))h.step++;return;}
   if(h.step===14){if(!h.require(!d.board("square-1")&&list.count===17&&!d.selectedId,"delete selected tab only"))return;if(h.click(h.get("soulArtboardRestore")))h.step++;return;}
   if(h.step===15){if(!h.require(list.count===18&&d.selectedId==="square-1"&&h.same(h.camera(),h.camera1)&&h.get("soulArtboardTab_square-1").selected,"restore stable tab and exact camera"))return;
      h.snapshot(h.get("soulWidgetFrame"),"soul-artboard-restored-tab");return;}
   if(h.step===16){console.info("SOUL_TABS_NATIVE_PASS central_strip=1 stable_tabs=18 independent_camera=2 exclusive_paint=1 overflow=1 restore=1 geometry=1 active_close=1 inactive_close=1 all_closed=1 exact_reopen=2");Qt.quit();}
  }
 }
}
