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
 property var witness:null
 property point zoomPoint:Qt.point(0,0)
 TestEvent{id:pointer}
 PanelWindow{
  screen:Quickshell.screens[0];anchors{bottom:true;right:true}
  implicitWidth:70;implicitHeight:70;color:"transparent"
  SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}
 }
 SoulW{id:window;screen:Quickshell.screens[0]}
 function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const m=find(c,name);if(m)return m;}return null;}
 function get(name){return find(window.contentItem,name);}
 function require(ok,label){if(!ok){console.error("SOUL_ARTBOARD_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(item,x,y){return item&&pointer.mouseClick(item,x??item.width/2,y??item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function enter(id,value){const input=get("soulArtboardInput_"+id),apply=get("soulArtboardApply_"+id);
    if(!input||!apply)return false;
    click(input);input.forceActiveFocus();
    // Native TextInput edit API supplies exact typed bytes in this private
    // layer-shell fixture; actual SET pointer exercises validator + owner.
    input.remove(0,input.length);input.insert(0,String(value));
    return input.text===String(value)&&input.acceptableInput&&click(apply);
 }
 function capture(item,name){h.waiting=true;item.grabToImage(img=>{if(!h.require(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;h.waiting=false;h.step++;});}
 function drag(item,dx,dy){const x=item.width/2,y=item.height/2;pointer.mousePress(item,x,y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(item,x+dx,y+dy,0,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(item,x+dx,y+dy,Qt.LeftButton,Qt.NoModifier,0);}
 Timer{
  interval:260;repeat:true;running:true
  onTriggered:{
   if(++h.ticks>180){h.require(false,"timeout "+h.step);return;}
   if(h.waiting||!dock.buttonItem.alternateArtworkReady)return;
   if(h.step===0){if(h.click(dock.buttonItem))h.step++;return;}
   if(h.step===23){if(h.require(!window.menuOpen,"closed")&&h.click(dock.buttonItem))h.step++;return;}
   if(h.step===150){if(h.require(!window.menuOpen,"distant camera close")&&h.click(dock.buttonItem))h.step=151;return;}
   const work=h.get("soulWorkspace"),d=window.artboardDraft,view=h.get("soulWorkspaceViewport"),v=h.get("soulWorkspaceVerticalBar"),b=h.get("soulWorkspaceHorizontalBar");
   if(!work||!view)return;
   if(h.step===1){const gear=h.get("soulRailTool_settings"),tool=h.get("soulRailTool_artboard"),square=h.get("soulWorkspaceSquare");
      if(!h.require(d.boardIds.join(",")==="square-1"&&d.selectedBoard.size===120&&square.width===120&&square.height===120
        &&Math.abs(square.mapToItem(view,60,60).x-view.width/2)<2&&Math.abs(square.mapToItem(view,60,60).y-view.height/2)<2
        &&gear&&tool&&tool.mapToItem(work,0,0).x<gear.mapToItem(work,0,0).x,"actual default centered square and adjacent artboard tool"))return;
      const checker=h.get("soulArtboardTransparencyPreview");if(!h.require(checker&&checker.width===120&&checker.height===120&&checker.tile===22&&checker.seed===d.selectedBoard.skySeed&&!("fill" in d.selectedBoard),"viewport-only star transparency aid, no document fill"))return;d.setGuideOpacity(45);h.step=99;return;}
   if(h.step===99){const checker=h.get("soulArtboardTransparencyPreview");if(!h.require(checker?.guideCoverage===45,"explicit patterned guide coverage for seed/drawing proof"))return;h.step=100;h.capture(checker,"soul-artboard-starfield");return;}
   if(h.step===101){h.step=1;h.capture(h.get("soulWidgetFrame"),"soul-artboard-default");return;}
   if(h.step===2){if(h.click(h.get("soulRailTool_artboard")))h.step++;return;}
   if(h.step===3){if(!h.require(window.artboardOpen&&h.get("soulArtboardControls")&&view.visible&&h.click(h.get("soulArtboardNew")),"contextual controls with live workspace, native New"))return;h.step++;return;}
   if(h.step===4){if(!h.require(d.boardIds.length===2&&d.selectedId==="square-2"&&d.board("square-1").size===120,"independent stable spawned square"))return;
      const pencil=h.get("soulPaneOneSection_2_button_2");if(!h.require(pencil?.selected&&view.brushActive&&h.click(pencil),"actual opening Pencil intentionally owns drawing; deselect it for board movement"))return;h.step=41;return;}
   if(h.step===41){const grip=h.get("soulArtboardGrip_square-2");if(!h.require(!view.brushActive&&grip?.enabled,"actual neutral canvas grip enabled"))return;h.witness=JSON.parse(JSON.stringify(d.selectedBoard));h.drag(grip,40,25);h.step=5;return;}
   if(h.step===5){if(!h.require(Math.abs(d.selectedBoard.x-h.witness.x-40)<2&&Math.abs(d.selectedBoard.y-h.witness.y-25)<2,"native selected drag logical units"))return;
      if(h.enter("square",240))h.step++;return;}
   if(h.step===6){if(!h.require(d.selectedBoard.size===240&&d.board("square-1").size===120,"actual exact numeric size only on selected board "+d.selectedBoard.size+" notice "+d.notice))return;
      if(h.enter("world-width",1000000))h.step++;return;}
   if(h.step===7){if(!h.require(d.documentWidth===1000000&&view.contentWidth===1000000,"million-unit horizontal world without pixel allocation"))return;
      if(h.enter("world-height",1000000))h.step++;return;}
   if(h.step===8){if(!h.require(d.documentHeight===1000000&&view.contentHeight===1000000&&h.get("soulVirtualArtboardPaint").width===view.width&&h.get("soulVirtualArtboardPaint").height===view.height,"viewport-only render in million square units"))return;
      h.witness=view.zoom;h.zoomPoint=view.logicalAt(view.width*.8,view.height*.65);
      pointer.mouseWheel(view,view.width*.8,view.height*.65,Qt.NoButton,Qt.ControlModifier,0,120,0);h.step++;return;}
   if(h.step===9){const q=view.logicalAt(view.width*.8,view.height*.65);
      if(!h.require(view.zoom>h.witness&&Math.abs(q.x-h.zoomPoint.x)<2&&Math.abs(q.y-h.zoomPoint.y)<2&&d.selectedBoard.size===240,"actual pointer-centric zoom independent of geometry "+[view.zoom,q,h.zoomPoint]))return;
      if(h.click(v,v.width/2,v.height-1)&&h.click(b,b.width-1,b.height/2))h.step++;return;}
   if(h.step===10){if(!h.require(Math.abs(view.contentX-b.contentEnd)<2&&Math.abs(view.contentY-v.contentEnd)<2,"actual scrollbars reach giant-world edges"))return;
      if(h.enter("pan-x",500000)&&h.enter("pan-y",500000))h.step++;return;}
   if(h.step===11){if(!h.require(Math.abs(d.cameraX-500000)<1&&Math.abs(d.cameraY-500000)<1,"exact distant coordinate jump"))return;
      if(h.click(h.get("soulArtboardNew")))h.step++;return;}
   if(h.step===12){if(!h.require(d.selectedId==="square-3"&&d.selectedBoard.x>500000&&d.selectedBoard.y>500000&&d.boardIds.length===3,"spawn actual board at distant visible center"))return;
      h.capture(h.get("soulWidgetFrame"),"soul-artboard-distant");return;}
   if(h.step===13){h.witness=JSON.parse(JSON.stringify(d.selectedBoard));const b=h.get("soulArtboardDelete");if(b?.available&&pointer.mouseClick(b,b.width/2,b.height/2,Qt.RightButton,Qt.NoModifier,0))h.step++;return;}
   if(h.step===14){if(!h.require(!d.board("square-3")&&d.board("square-1")&&d.board("square-2")&&!d.selectedId&&d.deleted,"delete selected only"))return;
      if(h.click(h.get("soulArtboardRestore")))h.step++;return;}
   if(h.step===15){if(!h.require(d.selectedId==="square-3"&&JSON.stringify(d.selectedBoard)===JSON.stringify(h.witness),"restore exact stable empty specimen"))return;
      h.witness={x:d.cameraX,y:d.cameraY,z:d.zoom};window.requestClose();h.step=150;return;}
   if(h.step===151){if(!h.require(window.menuOpen&&Math.abs(d.cameraX-h.witness.x)<1&&Math.abs(d.cameraY-h.witness.y)<1&&d.zoom===h.witness.z&&Math.abs(view.contentX/d.zoom-h.witness.x)<1,"exact distant camera retained across close/reopen"))return;if(h.click(h.get("soulRailTool_artboard")))h.step=152;return;}
   if(h.step===152){if(h.click(h.get("soulArtboardFit")))h.step=16;return;}
   if(h.step===16){if(!h.require(view.zoom<.01&&d.zoom>=d.minZoom&&d.selectedBoard.size===120&&view.worldWidth<=view.width+2&&view.worldHeight<=view.height+2,"fit huge document without geometry change"))return;
      h.capture(h.get("soulWidgetFrame"),"soul-artboard-fit");return;}
   if(h.step===17){if(h.click(h.get("soulArtboardCenter")))h.step++;return;}
   if(h.step===18){h.witness=JSON.stringify({boards:d.boards,x:d.cameraX,y:d.cameraY,zoom:d.zoom});if(h.click(h.get("soulRailTool_settings")))h.step++;return;}
   if(h.step===19){if(!h.require(window.settingsOpen&&h.get("soulLayoutEditor")&&!h.get("soulArtboardControls"),"Settings separate from artboards"))return;if(h.click(h.get("soulRailTool_settings")))h.step++;return;}
   if(h.step===20){if(!h.require(!window.settingsOpen&&h.get("soulArtboardControls")&&JSON.stringify({boards:d.boards,x:d.cameraX,y:d.cameraY,zoom:d.zoom})===h.witness,"prior layout settings preserve document and camera"))return;
      if(h.click(h.get("soulArtboardControlsClose")))h.step++;return;}
   if(h.step===21){if(!h.require(!window.artboardOpen&&view.visible&&!d.setDocumentExtent("width",100),"invalid shrink refuses exact geometry"))return;window.requestClose();h.step=23;return;}
   if(h.step===24){if(!h.require(window.menuOpen&&d.boardIds.length===3&&d.selectedId==="square-3"&&d.documentWidth===1000000&&d.documentHeight===1000000,"session document survives reopen"))return;
      console.info("SOUL_ARTBOARD_NATIVE_PASS default=1 spawn=2 drag=1 numeric=3 world=1000000 zoom_anchor=1 edge=2 pan=2 delete=1 restore=1 fit=1 settings=1 lifetime=1 camera_reopen=1 virtual=1");Qt.quit();}
  }
 }
}
