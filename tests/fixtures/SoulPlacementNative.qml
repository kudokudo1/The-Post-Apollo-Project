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
 property real oldTop:0
 property point zoomPoint:Qt.point(0,0)
 property var expected:null
 function names(){const n=["soulPaneOneButton"];for(const s of [2,3,4])for(let i=1;i<=(s===3?5:s===4?9:8);i++)n.push("soulPaneOneSection_"+s+"_button_"+i);n.push("soulPixelBrushButton","soulPaneOneSquareButton_1","soulPaneOneSquareButton_2");return n;}
 function visibleBoxes(){return names().map(n=>get(n)).filter(b=>b&&b.visible);}
 function fullyVisible(){const v=get("soulPaneOneBodyViewport");return visibleBoxes().every(b=>{const p=b.mapToItem(v,0,0);return b.width>=16&&b.height>=16&&p.x>=-.1&&p.y>=-.1&&p.x+b.width<=v.width+.1&&p.y+b.height<=v.height+.1;});}
 TestEvent{id:pointer}
 PanelWindow{
  screen:Quickshell.screens[0];anchors{bottom:true;right:true}
  implicitWidth:70;implicitHeight:70;color:"transparent"
  SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}
 }
 SoulW{id:window;screen:Quickshell.screens[0]}
 function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const m=find(c,name);if(m)return m;}return null;}
 function get(name){return find(window.contentItem,name);}
 function require(ok,label){if(!ok){console.error("SOUL_PLACEMENT_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(item,x,y){if(!item)return false;const view=get("soulLayoutEditorViewport");if(view&&(item.objectName.startsWith("soulLayout")||item.objectName.startsWith("soulTabs")))view.reveal(item);return pointer.mouseClick(item,x??item.width/2,y??item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function capture(item,name){h.waiting=true;item.grabToImage(img=>{if(!h.require(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;h.waiting=false;h.step++;});}
 Timer{
  interval:250;repeat:true;running:true
  onTriggered:{
   if(++h.ticks>200){h.require(false,"timeout "+h.step);return;}
   if(h.waiting||!dock.buttonItem.alternateArtworkReady)return;
   if(h.step===0){if(h.click(dock.buttonItem))h.step++;return;}
   const work=h.get("soulWorkspace"),d=window.layoutDraft,a=window.artboardDraft,tabBar=h.get("soulArtboardTabs"),area=h.get("soulWorkspaceViewportArea");
   if(!work||!tabBar)return;
   const pane=id=>h.get("soulNumberedPane_"+id),m=(id,n)=>h.get("soulPane"+id+"Mode_"+n);
   if(h.step===1){
    const manager=h.get("soulRailTool_artboard"),gear=h.get("soulRailTool_settings"),help=h.get("soulRailTool_help");
    if(!h.require(manager.mapToItem(work,0,0).x<gear.mapToItem(work,0,0).x&&gear.mapToItem(work,0,0).x<help.mapToItem(work,0,0).x&&help.soulName==="Kudo//Kudo2"&&!help.informationEnabled
      &&!h.get("soulRailTool_workspace")&&h.get("soulRail_left-inner").toolLength===0&&[1,2,3,4,5,6].every(id=>m(id,1)&&m(id,1).selected)&&m(2,1).labelText==="Tool Group"&&m(2,3)&&m(1,3)&&m(6,3)&&!m(3,3)&&!m(4,3)&&!m(5,3),"actual manager/gear/Soul order and final mode counts"))return;
    for(let i=1;i<=5;i++)if(!h.require(h.get("soulRightOuterGroupButton_"+i),"right group "+i))return;
    for(let i=1;i<=4;i++)if(!h.require(h.get("soulRightOuterIndividualButton_"+i),"right individual "+i))return;
    const divider=h.get("soulRightOuterDivider"),last=h.get("soulRightOuterGroupButton_5"),first=h.get("soulRightOuterIndividualButton_1"),rail=h.get("soulRail_right-outer");
    if(!h.require(divider.mapToItem(rail,0,0).y>last.mapToItem(rail,0,last.height).y&&first.mapToItem(rail,0,0).y>divider.mapToItem(rail,0,divider.height).y,"right outer inset divider between real groups"))return;
    const star=h.get("soulPaneOneBodyScrollbar"),body=h.get("soulPaneOneContents");
    if(!h.require((!star||!star.scrollable)&&!body.needsScroll,"no unnecessary Star scrollbar"))return;
    if(!h.require(body.layoutPlan.groups.every(g=>g&&g.cell>=16)&&h.visibleBoxes().length===26&&h.fullyVisible()&&body.layoutPlan.heights[0]<=32,"default full packing and compact first group"))return;
    // A small ordinary pointer motion must still activate rather than
    // start a relocation. The same gear then closes through its normal action.
    pointer.mousePress(gear,gear.width/2,gear.height/2,Qt.LeftButton,Qt.NoModifier,0);
    pointer.mouseMove(gear,gear.width/2+2,gear.height/2,10,Qt.LeftButton,Qt.NoModifier);
    pointer.mouseRelease(gear,gear.width/2+2,gear.height/2,Qt.LeftButton,Qt.NoModifier,0);h.step=100;return;}
   if(h.step===100){if(!h.require(work.editorOpen&&!work.placingKind,"subthreshold native rail click opens ordinary Settings"))return;if(h.click(h.get("soulRailTool_settings")))h.step=101;return;}
   if(h.step===101){if(!h.require(!work.editorOpen&&!work.placingKind,"ordinary click closes Settings without relocation"))return;d.setRailVisible("upper-2",true);h.step=2;return;}
   if(h.step===2){
      if(!h.require(h.click(m(3,2))&&d.paneMode(3)===2,"mode selected before move"))return;
      const g=h.get("soulPanePlacementGrip_3"),target=h.get("soulRail_upper-2"),p=target.mapToItem(g,target.width*.85,target.height/2);
      h.snapshot=JSON.stringify(d.panePlacements);h.zoomPoint=p;
      pointer.mousePress(g,g.width/2,g.height/2,Qt.LeftButton,Qt.NoModifier,0);
      pointer.mouseMove(g,g.width/2+8,g.height/2,10,Qt.LeftButton,Qt.NoModifier);
      pointer.mouseMove(g,p.x,p.y,20,Qt.LeftButton,Qt.NoModifier);
      h.step++;return;
   }
   if(h.step===3){
      const overlay=h.get("soulPlacementPreview");
      if(!h.require(work.placingKind==="pane"&&work.placementPreview?.railId==="upper-2"&&overlay.visible&&overlay.opacity===.15&&JSON.stringify(d.panePlacements)===h.snapshot,"held pane drag exact prospective footprint, unchanged owner"))return;
      h.expected=JSON.parse(JSON.stringify(work.placementPreview));h.capture(h.get("soulWidgetFrame"),"soul-placement-held");return;
   }
   if(h.step===4){
      const g=h.get("soulPanePlacementGrip_3");
      pointer.mouseRelease(g,h.zoomPoint.x,h.zoomPoint.y,Qt.LeftButton,Qt.NoModifier,0);h.step++;return;
   }
   if(h.step===5){
      const actual=pane(3),p=actual.mapToItem(work,0,0),e=h.expected;
      if(!h.require(d.paneLocation(3)==="upper-2"&&d.paneMode(3)===2&&Math.abs(p.x-e.x)<.1&&Math.abs(p.y-e.y)<.1&&Math.abs(actual.width-e.width)<.1&&Math.abs(actual.height-e.height)<.1&&!work.placingKind,"committed actual target size equals held preview"))return;
      h.capture(h.get("soulWidgetFrame"),"soul-placement-dropped");return;
   }
   if(h.step===6){
      const g=h.get("soulPanePlacementGrip_3"),target=h.get("soulWorkspaceViewportArea"),p=target.mapToItem(g,target.width/2,target.height/2);
      pointer.mousePress(g,g.width/2,g.height/2,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(g,p.x,p.y,0,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(g,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);h.step++;return;
   }
   if(h.step===7){
      if(!h.require(d.paneLocation(3)==="upper-2"&&!work.placingKind,"drop outside cancels"))return;
      if(!h.require(d.moveTool("view","left-inner",0),"place still-supported View for independent drag geometry"))return;h.step=70;return;
   }
   if(h.step===70){
      const t=h.get("soulRailTool_view"),target=h.get("soulRail_upper-1"),p=target.mapToItem(t,target.width*.65,target.height/2);
      h.zoomPoint=p;h.snapshot=JSON.stringify(d.placements);
      pointer.mousePress(t,t.width/2,t.height/2,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(t,t.width/2+10,t.height/2,0,Qt.LeftButton,Qt.NoModifier);pointer.mouseMove(t,p.x,p.y,0,Qt.LeftButton,Qt.NoModifier);h.step=8;return;
   }
   if(h.step===8){
      if(!h.require(work.placingKind==="tool"&&work.placementPreview?.railId==="upper-1"&&JSON.stringify(d.placements)===h.snapshot,"held tool drag no action or mutation"))return;
      h.expected=JSON.parse(JSON.stringify(work.placementPreview));const t=h.get("soulRailTool_view");pointer.mouseRelease(t,h.zoomPoint.x,h.zoomPoint.y,Qt.LeftButton,Qt.NoModifier,0);h.step++;return;
   }
   if(h.step===9){
      const t=h.get("soulRailTool_view"),p=t.mapToItem(work,0,0),e=h.expected;
      if(!h.require(d.location("view")==="upper-1"&&Math.abs(p.x-e.x)<.1&&Math.abs(p.y-e.y)<.1&&Math.abs(t.width-e.width)<.1&&Math.abs(t.height-e.height)<.1&&!work.placingKind,"actual tool placement matches prospective geometry"))return;
      h.step++;return;
   }
   if(h.step===10){
      const g=h.get("soulPanePlacementGrip_3"),target=h.get("soulRail_left-inner"),p=target.mapToItem(g,target.width/2,target.height-20);
      h.zoomPoint=p;pointer.mousePress(g,g.width/2,g.height/2,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(g,p.x,p.y,0,Qt.LeftButton,Qt.NoModifier);h.step++;return;
   }
   if(h.step===11){
      if(!h.require(work.placementPreview?.railId==="left-inner"&&d.paneLocation(3)==="upper-2","held horizontal to vertical"))return;
      h.expected=JSON.parse(JSON.stringify(work.placementPreview));const g=h.get("soulPanePlacementGrip_3");pointer.mouseRelease(g,h.zoomPoint.x,h.zoomPoint.y,Qt.LeftButton,Qt.NoModifier,0);h.step++;return;
   }
   if(h.step===12){
      const actual=pane(3),p=actual.mapToItem(work,0,0),e=h.expected;
      if(!h.require(d.paneLocation(3)==="left-inner"&&d.paneMode(3)===2&&d.panePlacements["left-inner"].slice(-1)[0]===3&&Math.abs(p.x-e.x)<.1&&Math.abs(p.y-e.y)<.1&&Math.abs(actual.width-e.width)<.1&&Math.abs(actual.height-e.height)<.1,"reverse exact bounds and insertion order, same mode"))return;
      console.info("SOUL_PLACEMENT_NATIVE_PASS pane=2 tool=1 exact_bounds=3 cancel=1 no_mutation_held=1");Qt.quit();
   }
  }
 }
}
