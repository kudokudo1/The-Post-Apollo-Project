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
 property var snapshot:null
 TestEvent{id:pointer}
 TestCase{id:mouse;when:false}
 PanelWindow{
  screen:Quickshell.screens[0];anchors{bottom:true;right:true}
  implicitWidth:70;implicitHeight:70;color:"transparent"
  SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}
 }
 SoulW{id:window;screen:Quickshell.screens[0]}
 function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const m=find(c,name);if(m)return m;}return null;}
 function get(name){return find(window.contentItem,name);}
 function require(ok,label){if(!ok){console.error("SOUL_STROKE_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(item){if(!item)return false;const view=get("soulLayoutEditorViewport");if(view&&item.objectName.startsWith("soulLayout"))view.reveal(item);return pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function drag(item,dx,dy){const x=item.width/2,y=item.height/2;pointer.mousePress(item,x,y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(item,x+dx,y+dy,0,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(item,x+dx,y+dy,Qt.LeftButton,Qt.NoModifier,0);}
 function dragFader(slider,goal){const thumb=find(slider,"selectorHardwareThumb");if(!require(thumb&&slider.handleTravel()>0,"real PX6 thumb"))return;
    const p=thumb.mapToItem(slider,thumb.width/2,thumb.height/2);
    const dest=p.y+slider.handleYForValue(goal)-slider.handleYForValue(slider.currentValue);
    mouse.mousePress(slider,p.x,p.y);mouse.mouseMove(slider,p.x,dest,20,Qt.LeftButton);mouse.mouseRelease(slider,p.x,dest);}
 function capture(item,name){h.waiting=true;item.grabToImage(img=>{if(!h.require(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;h.waiting=false;h.step++;});}
 Timer{
  interval:300;repeat:true;running:true
  onTriggered:{
   if(++h.ticks>140){h.require(false,"timeout "+h.step);return;}
   if(h.waiting||!dock.buttonItem.alternateArtworkReady)return;
   if(h.step===0){if(h.click(dock.buttonItem))h.step++;return;}
   const work=h.get("soulWorkspace"),d=window.layoutDraft,a=window.artboardDraft,top=h.get("soulStrokeFader_thickness"),bottom=h.get("soulStrokeFader_opacity");
   if(!work||!top||!bottom||!top.visible||!bottom.visible)return;
   const pane=id=>h.get("soulNumberedPane_"+id),stack=id=>h.get("soulPaneStack_"+id),band=h.get("soulStrokeFaderBand"),tabs=h.get("soulArtboardTabs"),central=h.get("soulCentralWorkspace"),viewArea=h.get("soulWorkspaceViewportArea"),actualBtn=h.find(pane(1),"soulPaneOneButton");
   if(h.step===1){
     const manager=h.get("soulRailTool_artboard"),gear=h.get("soulRailTool_settings");
     if(!h.require(manager.mapToItem(work,0,0).x<gear.mapToItem(work,0,0).x&&h.get("soulArtboardTabList").count===1&&a.boardIds.length===1
        &&pane(1).height===480&&stack("left-outer").height>pane(1).height+30&&h.get("soulPaneEnd_1")
        &&band.y>=tabs.y+tabs.height&&band.y+band.height<=h.get("soulWorkspaceHorizontalBar").y&&band.x+band.width<=viewArea.x
        &&top.maximumValue===1000&&top.currentValue===10&&bottom.maximumValue===100&&bottom.currentValue===100
        &&top.verticalTrackPaint===null&&bottom.verticalTrackPaint!==null&&h.get("soulStrokeOpacityGuideTrack")?.height>0
        &&top.quietVerticalGripLight&&top.emissiveVerticalRail&&top.insetMetalVerticalTrack&&top.compactVerticalStep&&top.slimVerticalTrack,
        "real initial artboard, independent pane1 gap, central faders and exact stacked PX6 geometry with guide paint only on opacity"))return;
     h.capture(h.get("soulWidgetFrame"),"soul-faders-default");return;}
   if(h.step===2){if(h.click(h.get("soulRailTool_artboard")))h.step++;return;}
   if(h.step===3){const b=h.get("soulArtboardDelete");if(b?.available&&pointer.mouseClick(b,b.width/2,b.height/2,Qt.RightButton,Qt.NoModifier,0))h.step++;return;}
   if(h.step===4){if(!h.require(a.boardIds.length===0&&h.get("soulArtboardTabList").count===0&&!a.selectedId,"actual zero boards zero tabs no auto-create"))return;if(h.click(h.get("soulArtboardRestore")))h.step++;return;}
   if(h.step===5){if(!h.require(a.boardIds.length===1&&a.selectedId==="square-1"&&h.get("soulArtboardTabList").count===1,"restore exact real tab"))return;if(h.click(h.get("soulArtboardControlsClose")))h.step++;return;}
   if(h.step===6){h.snapshot={pane2:pane(2).height,pane3:pane(3).height,pane4:pane(4).height,board:JSON.stringify(a.boards)};h.drag(h.get("soulPaneEnd_1"),0,-70);h.step++;return;}
   if(h.step===7){if(!h.require(Math.abs(pane(1).height-410)<2&&Math.abs(pane(2).height-h.snapshot.pane2)<1&&Math.abs(pane(3).height-h.snapshot.pane3)<1,"independent only pane 1 shrinks, neighbor untouched"))return;h.drag(h.get("soulPaneEnd_4"),0,-60);h.step++;return;}
   if(h.step===8){if(!h.require(Math.abs(pane(4).height-(h.snapshot.pane4-60))<2&&Math.abs(pane(2).height-h.snapshot.pane2)<2&&Math.abs(pane(3).height-h.snapshot.pane3)<2&&pane(4).y+pane(4).height<stack("left-inner").height-50,"last pane independent gap, siblings unchanged"))return;
      h.dragFader(top,100);h.step++;return;}
   if(h.step===9){if(!h.require(Math.abs(d.activeStroke.thickness-100)<3&&top.currentValue===d.activeStroke.thickness&&h.get("soulStrokeReadout_thickness").text===d.activeStroke.thickness+"px","actual pointer thickness px within full 1000px brush range"))return;
      const fill=h.get("soulStrokeIndicatorFill_thickness");if(!h.require(Math.abs(fill.width/fill.parent.width-d.activeStroke.thickness/1000)<.01,"top actual level indicator"))return;
      h.dragFader(bottom,40);h.step++;return;}
   if(h.step===10){if(!h.require(Math.abs(d.activeStroke.opacity-40)<3&&h.get("soulStrokeReadout_opacity").text===d.activeStroke.opacity+"%"&&JSON.stringify(a.boards)===h.snapshot.board,"actual opacity percentage, no artboard mutation"))return;
      h.snapshot.thickness=d.activeStroke.thickness;h.snapshot.opacity=d.activeStroke.opacity;if(h.click(actualBtn))h.step++;return;}
   if(h.step===11){if(!h.require(d.paneOneActiveButton==="0:0"&&d.activeStroke.thickness===10&&d.activeStroke.opacity===100,"active tool own default stroke settings"))return;
      h.dragFader(top,150);h.step++;return;}
   if(h.step===12){if(!h.require(Math.abs(d.activeStroke.thickness-150)<3,"active tool actual thickness separate"))return;h.snapshot.toolThickness=d.activeStroke.thickness;if(h.click(actualBtn))h.step++;return;}
   if(h.step===13){if(!h.require(!d.paneOneActiveButton&&d.activeStroke.thickness===h.snapshot.thickness&&d.activeStroke.opacity===h.snapshot.opacity,"workspace settings restored when tool closes"))return;if(h.click(actualBtn))h.step++;return;}
   if(h.step===14){if(!h.require(d.activeStroke.thickness===h.snapshot.toolThickness&&d.activeStroke.opacity===100,"same tool retains stroke settings"))return;
      h.capture(h.get("soulWidgetFrame"),"soul-faders-resized");return;}
   if(h.step===15){if(h.click(h.get("soulRailTool_artboard")))h.step++;return;}
   if(h.step===16){if(h.click(h.get("soulArtboardNew")))h.step++;return;}
   if(h.step===17){if(!h.require(a.selectedId==="square-2"&&d.activeStroke.thickness===h.snapshot.toolThickness&&d.activeStroke.opacity===100,"tab switch preserves current active tool settings"))return;
      if(h.click(h.get("soulArtboardTab_square-1")))h.step++;return;}
   if(h.step===18){if(!h.require(a.selectedId==="square-1"&&d.activeStroke.thickness===h.snapshot.toolThickness,"return tab preserves active tool settings"))return;if(h.click(h.get("soulArtboardControlsClose")))h.step++;return;}
   if(h.step===19){if(h.click(h.get("soulRailTool_settings")))h.step++;return;}
   if(h.step===20){d.setRailVisible("upper-2",true);if(h.click(h.get("soulLayoutSelectRail_upper-2"))&&h.click(h.get("soulLayoutPane_1"))&&h.click(h.get("soulLayoutPlacePane")))h.step++;return;}
   if(h.step===21){if(!h.require(d.paneLocation(1)==="upper-2"&&Math.abs(pane(1).width-410)<2,"independent length transfers onto horizontal destination"))return;h.drag(h.get("soulPaneEnd_1"),-35,0);h.step++;return;}
   if(h.step===22){if(!h.require(Math.abs(pane(1).width-375)<2&&d.fixedPaneExtent(1)===375&&d.paneOneActiveButton==="0:0","horizontal independent end drag, stable tool"))return;console.info("SOUL_STROKE_NATIVE_PASS pane_gap=1 independent_end=3 retained_neighbors=1 manager_left=1 empty_tabs=1 fader_px6=2 thickness=1 opacity=1 indicator=1 tool_state=1 tab_state=1 no_artboard_mutation=1");Qt.quit();}
  }
 }
}
