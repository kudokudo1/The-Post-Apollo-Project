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
 function names(){const n=["soulPaneOneButton"];for(const s of [2,3,4])for(let i=1;i<=(s===3?5:s===4?9:8);i++)n.push("soulPaneOneSection_"+s+"_button_"+i);n.push("soulPixelBrushButton","soulPaneOneSquareButton_1","soulPaneOneSquareButton_2");return n;}
 function visibleBoxes(){return names().map(n=>get(n)).filter(b=>b&&b.visible);}
 function fullyVisible(){const v=get("soulPaneOneBodyViewport");return visibleBoxes().every(b=>{const p=b.mapToItem(v,0,0),minimum=b.objectName.startsWith("soulPaneOneSquareButton_")&&v.width<26?12:16;return b.width>=minimum&&b.height>=minimum&&p.x>=-.1&&p.y>=-.1&&p.x+b.width<=v.width+.1&&p.y+b.height<=v.height+.1;});}
 TestEvent{id:pointer}
 PanelWindow{
  screen:Quickshell.screens[0];anchors{bottom:true;right:true}
  implicitWidth:70;implicitHeight:70;color:"transparent"
  SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}
 }
 SoulW{id:window;screen:Quickshell.screens[0]}
 function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const m=find(c,name);if(m)return m;}return null;}
 function get(name){return find(window.contentItem,name);}
 function require(ok,label){if(!ok){console.error("SOUL_TOOLS_HELP_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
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
      &&[1,2,3,4,5,6].every(id=>m(id,1)&&m(id,1).selected)&&m(2,1).labelText==="Tool Group"&&m(2,3)&&m(1,3)&&m(6,3)&&!m(3,3)&&!m(4,3)&&!m(5,3),"actual manager/gear/Soul order and final mode counts"))return;
    for(let i=1;i<=5;i++)if(!h.require(h.get("soulRightOuterGroupButton_"+i),"right group "+i))return;
    for(let i=1;i<=4;i++)if(!h.require(h.get("soulRightOuterIndividualButton_"+i),"right individual "+i))return;
    const divider=h.get("soulRightOuterDivider"),last=h.get("soulRightOuterGroupButton_5"),first=h.get("soulRightOuterIndividualButton_1"),rail=h.get("soulRail_right-outer");
    if(!h.require(divider.mapToItem(rail,0,0).y>last.mapToItem(rail,0,last.height).y&&first.mapToItem(rail,0,0).y>divider.mapToItem(rail,0,divider.height).y,"right outer inset divider between real groups"))return;
    const star=h.get("soulPaneOneBodyScrollbar"),body=h.get("soulPaneOneContents");
    if(!h.require((!star||!star.scrollable)&&!body.needsScroll,"no unnecessary Star scrollbar"))return;
    if(!h.require(body.layoutPlan.groups.every(g=>g&&g.cell>=16)&&h.visibleBoxes().length===26&&h.fullyVisible()&&body.layoutPlan.heights[0]<=32,"default full packing and compact first group"))return;
    h.capture(h.get("soulWidgetFrame"),"soul-help-modes-default");return;}
   if(h.step===2){h.snapshot=JSON.stringify({boards:a.boards,selected:a.selectedId,x:a.cameraX,y:a.cameraY,z:a.zoom});if(h.click(h.get("soulRailTool_help")))h.step++;return;}
   if(h.step===3){if(!h.require(window.helpOpen&&h.get("soulHelpPanel")&&JSON.stringify({boards:a.boards,selected:a.selectedId,x:a.cameraX,y:a.cameraY,z:a.zoom})===h.snapshot,"actual compact Soul Help no doc or camera mutation"))return;h.capture(h.get("soulWidgetFrame"),"soul-help-panel");return;}
   if(h.step===4){if(h.click(h.get("soulHelpBack")))h.step++;return;}
   if(h.step===5){if(!h.require(!window.helpOpen&&h.click(h.get("soulPaneOneButton"))&&d.paneOneActiveButton==="0:0","actual initial palette tool"))return;if(h.click(m(1,2)))h.step++;return;}
   if(h.step===6){if(!h.require(d.paneMode(1)===2&&!h.get("soulPaneOneButton")&&d.paneOneActiveButton==="0:0"&&h.get("soulPane1ModeStatus").text==="MODE 2","Pane 1 mode separate from palette tool"))return;if(h.click(m(1,3)))h.step++;return;}
   if(h.step===7){if(!h.require(d.paneMode(1)===3&&h.get("soulPane1ModeStatus").text==="MODE 3"&&h.click(m(1,1)),"Pane 1 mode three and return"))return;h.step++;return;}
   if(h.step===8){if(!h.require(h.get("soulPaneOneButton").selected&&h.click(m(2,2))&&h.click(m(3,2))&&h.click(m(4,2))&&h.click(m(5,2))&&h.click(m(6,3)),"actual independent mode pointers"))return;h.step++;return;}
   if(h.step===9){if(!h.require(d.paneMode(2)===2&&h.get("soulPane2ModeStatus").text==="Sliders"&&d.paneMode(3)===2&&d.paneMode(4)===2&&d.paneMode(5)===2&&d.paneMode(6)===3&&h.get("soulPane4TopButton_1")&&h.get("soulPane4TopButton_2")&&h.get("soulPane4CornerButton_1")&&h.get("soulPane4ColorHistoryMode"),"all independent, Pane 4 History shares real gear and Save controls"))return;if(h.click(m(4,1)))h.step++;return;}
   if(h.step===10){const b=h.get("soulPane4ModeScrollbar");const topButton=h.get("soulPane4TopButton_1"),bottomButton=h.get("soulPane4CornerButton_1");if(!h.require(topButton&&bottomButton&&topButton.width===bottomButton.width&&topButton.height===bottomButton.height,"identical Pane4 top/bottom action button metrics"))return;if(!h.require(h.get("soulPane4TopButton_1")&&h.get("soulPane4TopButton_2")&&h.get("soulPane4CornerButton_1")&&h.get("soulPane4CornerButton_2")&&h.get("soulPane4CornerButton_3")&&b&&b.handleStyle==="star"&&b.flickable===h.get("soulPane4ModeOneViewport"),"Pane4 mode1 pinned 2 top +3 bottom and actual scroll owner"))return;
      const choice=h.get("soulPane4Choice");if(!h.require(choice&&choice.currentIndex===0&&h.click(choice),"actual Pane4 native dropdown"))return;h.step=101;return;}
   if(h.step===101){const choice=h.get("soulPane4Choice");const opt=h.find(choice.popup.contentItem,"soulPane4ChoiceOption_2");if(!h.require(choice.popup.visible&&opt&&h.click(opt)&&d.colorSetDraft.selectedId==="set-2"&&d.paneMode(4)===1,"dropdown selects actual second color set only"))return;
      const specimen=h.get("soulPane4CornerButton_2");pointer.mousePress(specimen,specimen.width/2,specimen.height/2,Qt.LeftButton,Qt.NoModifier,0);if(!h.require(specimen.pressed,"native Pane4 specimen press"))return;pointer.mouseRelease(specimen,specimen.width/2,specimen.height/2,Qt.LeftButton,Qt.NoModifier,0);
      h.oldTop=area.y;if(h.click(h.get("soulRailTool_settings")))h.step=11;return;}
   if(h.step===11){if(h.click(h.get("soulTabsHideSingle")))h.step++;return;}
   if(h.step===12){if(!h.require(d.hideSingleTab&&!tabBar.visible&&tabBar.height===0&&area.y<h.oldTop-20&&a.selectedId==="square-1"&&a.boardIds.length===1,"hide with one page reclaims real space"))return;if(h.click(h.get("soulRailTool_artboard")))h.step++;return;}
   if(h.step===13){if(h.click(h.get("soulArtboardNew")))h.step++;return;}
   if(h.step===14){if(!h.require(a.boardIds.length===2&&tabBar.visible&&tabBar.height===34&&area.y===h.oldTop,"two pages reveal actual strip"))return;if(h.click(h.get("soulRailTool_settings")))h.step++;return;}
   if(h.step===15){if(h.click(h.get("soulTabsAutoHide")))h.step++;return;}
   if(h.step===16){if(!h.require(d.autoHideTabs&&d.hideSingleTab,"independent settings booleans"))return;if(h.click(h.get("soulRailTool_settings")))h.step++;return;}
   if(h.step===17){h.snapshot=JSON.stringify({id:a.selectedId,x:a.cameraX,y:a.cameraY,z:a.zoom});pointer.mouseMove(h.get("managedHeaderClose"),10,10,0,Qt.NoButton,Qt.NoModifier);h.step++;return;}
   if(h.step>=18&&h.step<=21){h.step++;return;}
   if(h.step===22){if(!h.require(!tabBar.visible&&area.y===h.oldTop&&JSON.stringify({id:a.selectedId,x:a.cameraX,y:a.cameraY,z:a.zoom})===h.snapshot,"auto-hide stable reserved lane and camera"))return;const zone=h.get("soulTabsRevealZone");pointer.mouseMove(zone,zone.width/2,zone.height/2,0,Qt.NoButton,Qt.NoModifier);h.step++;return;}
   if(h.step===23){if(!h.require(tabBar.visible&&tabBar.opacity>.5&&h.get("soulArtboardTab_square-1")&&area.y===h.oldTop,"actual hover reveal independent of hidden tab strip"))return;h.capture(h.get("soulWidgetFrame"),"soul-tabs-hover-reveal");return;}
   if(h.step===24){if(!h.require(h.click(h.get("soulArtboardTab_square-1")),"actual revealed tab pointer"))return;h.step++;return;}
   if(h.step===25){if(!h.require(a.selectedId==="square-1"&&d.paneMode(3)===2&&d.paneMode(4)===1&&d.paneMode(5)===2&&d.paneMode(6)===3,"mode and tab states independent"))return;
      d.setExtent("left-outer",76);d.setPaneExtent(1,280);h.step++;return;}
   if(h.step===26){const body=h.get("soulPaneOneContents");if(!h.require(!body.needsScroll&&h.visibleBoxes().length===26&&h.fullyVisible()&&body.layoutPlan.heights[0]<=32,"wide compact fits all boxes, without Star"))return;
      for(let i=1;i<=4;i++){const div=h.get("soulPaneOneDivider_"+i),group=h.get("soulPaneOneSection_"+i);if(!h.require(Math.abs(div.y+div.height/2-group.y-group.height)<.1,"divider follows actual group "+i))return;}
      h.capture(h.get("soulWidgetFrame"),"soul-tools-wide");return;}
   if(h.step===27){d.setExtent("left-outer",40);d.setPaneExtent(1,160);h.step++;return;}
   if(h.step===28){const body=h.get("soulPaneOneContents"),star=h.get("soulPaneOneBodyScrollbar");if(!h.require(body.needsScroll&&body.showGutter&&star&&star.scrollable&&star.starHandleSize===14&&h.visibleBoxes().length>0&&h.visibleBoxes().length<26&&h.fullyVisible(),"true overflow admits canonical Star, never clipped buttons"))return;
      if(!h.require(h.click(star,star.width/2,star.height-1)&&star.flickable.contentY>0,"actual Star pointer end"))return;h.step++;return;}
   if(h.step===29){const b=h.get("soulPaneOneSquareButton_2"),front=h.get("soulPaneOneSquareButton_1");if(!h.require(b&&front&&b.visible&&front.visible&&b.width>=12&&front.width>=12&&b.x>front.x&&b.y>front.y&&h.fullyVisible()&&h.click(b,b.width-2,b.height-2)&&b.selected&&d.colorDraft.activeSlot==="secondary"&&d.paneOneActiveButton==="0:0","bottom diagonal ink fully reachable by scroll, actual selected color retains active tool"))return;h.capture(h.get("soulWidgetFrame"),"soul-tools-overflow");return;}
   if(h.step===30){d.setExtent("left-inner",120);h.step++;return;}
   if(h.step===31){if(!h.require(h.click(m(2,3))&&d.paneMode(2)===3&&h.get("soulPane2ModeStatus").text==="MODE 3","Pane2 third independent mode"))return;d.setPaneVisible(2,false);h.step++;return;}
   if(h.step===32){if(!h.require(!pane(2)&&d.paneMode(2)===3,"hidden pane keeps mode"))return;d.setPaneVisible(2,true);h.step++;return;}
   if(h.step===33){if(!h.require(m(2,3)?.selected&&d.paneMode(2)===3&&h.click(m(2,1))&&h.get("soulPane2ModeStatus").text==="Tool Group","reopened pane mode retained and actual Tool Group route"))return;h.step++;return;}
   if(h.step===34){d.setRailVisible("upper-2",true);d.placePane(2,"upper-2");h.step++;return;}
   if(h.step===35){if(!h.require(d.paneLocation(2)==="upper-2"&&m(2,1)?.selected&&h.click(m(2,2))&&d.paneMode(2)===2,"relocation retains actual mode and pointer switch"))return;h.step++;return;}
   if(h.step===36){console.info("SOUL_TOOLS_HELP_NATIVE_PASS help=1 right_buttons=9 star=14 pane_modes=6 pane4_buttons=5 dropdown=1 hide_single=1 auto_reveal=1 no_doc_mutation=1 packed=26 overflow=1 complete_rows=1");Qt.quit();}
  }
 }
}
