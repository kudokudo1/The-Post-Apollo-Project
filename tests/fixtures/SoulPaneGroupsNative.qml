import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"
ShellRoot{
 id:h
 property string phase:Quickshell.env("SOUL_GROUP_PHASE")||"write"
 property int step:0
 property int ticks:0
 property bool waiting:false
 property point target:Qt.point(0,0)
 property var held:null
 property var oldNeighbor:null
 property var oldSlot:null
 property real prior:0
 property string priorText:""
 TestEvent{id:pointer}
 SoulLayoutDraft{id:policyOwner}
 SoulW{id:w;screen:Quickshell.screens[0];menuOpen:true}
 function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const p=find(c,name);if(p)return p;}return null;}
 function get(name){return find(w.contentItem,name);}
 function pane(id){return get("soulNumberedPane_"+id);}
 function require(ok,why){if(!ok){console.error("SOUL_GROUP_FAIL",why);waiting=true;Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return !!i&&i.visible&&pointer.mouseClick(i,i.width/2,Math.max(2,i.height-4),Qt.LeftButton,Qt.NoModifier,0);}
 function startDrag(grip,to,x,y){if(!grip||!to)return false;target=to.mapToItem(grip,x,y);pointer.mouseMove(grip,grip.width/2,grip.height/2,10,Qt.NoButton,Qt.NoModifier);pointer.mousePress(grip,grip.width/2,grip.height/2,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(grip,target.x,target.y,10,Qt.LeftButton,Qt.NoModifier);return true;}
 function release(grip){pointer.mouseRelease(grip,target.x,target.y,Qt.LeftButton,Qt.NoModifier,0);}
 function titleGrip(id,name){const grip=h.get("soulPanePlacementGrip_"+id),title=h.get(name);if(!grip||!title||grip.title!==title||title.documentSelectionRole!=="exclude")return null;
    const center=title.mapToItem(grip,title.width/2,title.height/2);return Math.abs(center.x-grip.width/2)<1&&Math.abs(center.y-grip.height/2)<1?grip:null;}
 function snapshot(item){const p=item.mapToItem(get("soulWorkspace"),0,0);return [p.x,p.y,item.width,item.height];}
 function equalGeometry(a,b){return !!a&&!!b&&a.every((x,i)=>Math.abs(x-b[i])<.3);}
 function capture(item,name){waiting=true;item.grabToImage(img=>{img.saveToFile((Quickshell.env("PA_MANIFEST_OUT")||Quickshell.env("PA_INPUT_OUT"))+"/"+name+".png");waiting=false;step++;});}
 Timer{interval:240;running:true;repeat:true;onTriggered:{
  if(h.waiting)return;if(++h.ticks>180){h.require(false,"timeout "+h.step);return;}
  const d=w.layoutDraft,p=w.layoutPreferences,work=h.get("soulWorkspace");
  if(!p.loaded||!work)return;
  if(h.phase==="read"){
      const group=d.paneGroup(3),q=h.pane(3);
      if(!q||!h.get("soulPane3ColorSliders"))return;
      if(!h.require(p.ready&&!p.dirty&&JSON.stringify(group)==='{"members":[3,7],"active":3}'&&d.paneMode(3)===2&&d.paneLocation(3)==="right-inner"&&d.paneLocation(7)==="right-inner"&&d.fixedPaneExtent(3)>0&&!h.pane(7)&&h.get("soulPaneGroupTab_7"),"cold exact group/member/mode/extent and one mounted pane"))return;
      console.info("SOUL_GROUP_PASS read");Qt.quit();return;
  }
  if(h.step===0){
      if(!h.require(policyOwner.stackPane(7,3)&&policyOwner.stackPane(4,3)&&JSON.stringify(policyOwner.paneGroup(3).members)==="[3,7,4]"&&policyOwner.setPaneVisible(4,false)&&policyOwner.activePaneForSlot(3)===3&&policyOwner.unstackPane(7)&&JSON.stringify(policyOwner.paneGroup(3).members)==="[3,4]"&&policyOwner.setPaneVisible(4,true)&&policyOwner.selectGroupPane(4)&&policyOwner.activePaneForSlot(3)===4,"actual owner multi-member, hidden active fallback and middle unstack"))return;
      if(!h.require(p.ready&&!d.paneGroups.length&&h.pane(3)&&h.pane(7)&&h.click(h.get("soulPane3Mode_2"))&&d.paneMode(3)===2,"independent initial panes, saved mode 2"))return;
      h.priorText=d.layoutSnapshotText;const q=h.pane(3),g=h.get("soulPanePlacementGrip_8");
      if(!h.require(g&&!g.title&&h.startDrag(g,q,q.width/2,q.height/2),"existing P8 corner grip remains usable"))return;
      h.step=800;return;
  }
  if(h.step===800){
      if(!h.require(work.placementPreview?.stackTarget===3&&work.placingId===8,"actual P8 drag still previews a stack"))return;
      const g=h.get("soulPanePlacementGrip_8"),center=h.get("soulCentralWorkspace");h.target=center.mapToItem(g,center.width/2,center.height/2);
      pointer.mouseMove(g,h.target.x,h.target.y,10,Qt.LeftButton,Qt.NoModifier);h.release(g);h.step=801;return;
  }
  if(h.step===801){
      if(!h.require(!work.placingKind&&d.layoutSnapshotText===h.priorText,"cancel P8 outside rails, no layout edit"))return;
      const q=h.pane(3),grip=h.titleGrip(7,"soulPane7Heading");
      if(!h.require(grip&&grip.width>=8&&grip.width<=12,"actual P7 inline star is the full dedicated drag surface"))return;
      if(h.startDrag(grip,q,q.width/2,q.height/2))h.step=1;return;
  }
  if(h.step===1){
      if(!h.require(work.placementPreview?.stackTarget===3&&work.placementPreview.kind==="pane"&&d.layoutSnapshotText===h.priorText&&h.get("soulPlacementPreview").border.width===2,"real center drag explicit stack preview, no owner mutation"))return;
      h.held=JSON.parse(JSON.stringify(work.placementPreview));h.capture(h.get("soulWidgetFrame"),"soul-group-held");return;
  }
  if(h.step===2){h.release(h.get("soulPanePlacementGrip_7"));h.step++;return;}
  if(h.step===3){
      const group=d.paneGroup(3),q=h.pane(7);
      if(!h.require(group&&JSON.stringify(group.members)==="[3,7]"&&group.active===7&&JSON.stringify(d.visiblePanes("left-inner"))==="[2,3,8,4]"&&q&&!h.pane(3)&&!h.get("soulPane3ColorSliders")&&h.get("soulPane7BrushSizes")&&h.equalGeometry(h.snapshot(q),[h.held.x,h.held.y,h.held.width,h.held.height]),"one actual slot at exact held footprint; hidden member unloaded"))return;
      h.oldSlot=h.snapshot(q);h.oldNeighbor=h.pane(2);
      if(h.click(h.get("soulPaneGroupTab_3")))h.step++;return;
  }
  if(h.step===4){
      if(!h.require(d.paneGroup(3).active===3&&h.pane(3)&&!h.pane(7)&&!h.get("soulPane7BrushSizes")&&h.get("soulPane3ColorSliders")&&d.paneMode(3)===2&&h.equalGeometry(h.oldSlot,h.snapshot(h.pane(3)))&&h.pane(2)===h.oldNeighbor,"upper selector actual switch, same footprint, mode retained, neighboring pane not remounted"))return;
      const q=h.pane(3);h.prior=q.height;const gr=h.get("soulPaneSplitter_3_8");
      if(!h.require(gr&&d.paneSlotId(7)===3,"actual group splitter owns anchor"))return;
      pointer.mouseClick(gr,gr.width/2,gr.height/2,Qt.MiddleButton,Qt.NoModifier,0);
      if(!h.require(d.boundaryLocked(d.splitterBoundaryKey(3,8)),"group anchor splitter lock"))return;
      pointer.mousePress(gr,gr.width/2,gr.height/2,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(gr,gr.width/2,gr.height/2-22,10,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(gr,gr.width/2,gr.height/2-22,Qt.LeftButton,Qt.NoModifier,0);
      if(!h.require(Math.abs(h.pane(3).height-h.prior)<.3,"locked group splitter refuses real drag"))return;
      pointer.mouseClick(gr,gr.width/2,gr.height/2,Qt.MiddleButton,Qt.NoModifier,0);
      if(!h.require(!d.boundaryLocked(d.splitterBoundaryKey(3,8)),"group anchor unlocked"))return;
      pointer.mousePress(gr,gr.width/2,gr.height/2,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(gr,gr.width/2,gr.height/2-22,10,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(gr,gr.width/2,gr.height/2-22,Qt.LeftButton,Qt.NoModifier,0);h.step++;return;
  }
  if(h.step===5){
      if(!h.require(h.pane(3).height<h.prior-15,"real grouped slot resizes independently"))return;
      const q=h.pane(3),gr=h.get("soulPaneEnd_3");h.prior=q.height;
      if(!h.require(h.click(h.get("soulPaneGroupTab_7")),"switch to unstack member"))return;h.step++;return;
  }
  if(h.step===6){if(!h.require(d.paneGroup(7).active===7&&Math.abs(h.pane(7).height-h.prior)<.3&&h.click(h.get("soulPaneGroupUnstack_3")),"actual unstack control for selected member"))return;h.step++;return;}
  if(h.step===7){if(!h.require(!d.paneGroups.length&&h.pane(3)&&h.pane(7)&&d.paneMode(3)===2&&JSON.stringify(d.visiblePanes("left-inner"))==="[2,3,7,8,4]","both original panes restored independently"))return;
    const q=h.pane(3),g=h.titleGrip(7,"soulPane7Heading");if(h.startDrag(g,q,q.width/2,q.height/2))h.step++;return;}
  if(h.step===8){if(!h.require(work.placementPreview?.stackTarget===3,"second actual stack preview "+JSON.stringify(work.placementPreview)+" kind="+work.placingKind))return;h.release(h.get("soulPanePlacementGrip_7"));h.step++;return;}
  if(h.step===9){if(!h.require(h.click(h.get("soulPaneGroupTab_3")),"switch retained mode before moving whole stack"))return;h.step++;return;}
  if(h.step===10){
      const rail=h.get("soulRail_right-inner");if(!h.require(rail&&d.paneGroup(3).active===3,"active group before cross rail"))return;
      const title=h.titleGrip(3,"soulPaneHeading_3");
      if(!h.require(title&&title.width>24,"actual full P3 title moves the group without selecting text"))return;
      if(h.startDrag(title,rail,rail.width/2,rail.height-5))h.step++;return;
  }
  if(h.step===11){if(!h.require(work.placementPreview?.stackTarget===null&&work.placementPreview.railId==="right-inner","edge drop retains ordinary group move"))return;h.release(h.get("soulPanePlacementGrip_3"));h.step++;return;}
  if(h.step===12){
      if(!h.require(d.paneLocation(3)==="right-inner"&&d.paneLocation(7)==="right-inner"&&JSON.stringify(d.paneGroup(3).members)==="[3,7]"&&h.pane(3)&&!h.pane(7),"whole group moved as contiguous slot"))return;
      d.setPaneExtent(3,120);h.capture(h.get("soulWidgetFrame"),"soul-group-moved");return;
  }
  if(h.step===13){w.requestClose();h.step++;return;}
  if(h.step===14){
      if(p.saving)return;if(!h.require(!w.menuOpen&&!p.dirty&&p.confirmedText===d.layoutSnapshotText,"actual durable local group preference save"))return;
      console.info("SOUL_GROUP_PASS write");Qt.quit();
  }
 }}
}
