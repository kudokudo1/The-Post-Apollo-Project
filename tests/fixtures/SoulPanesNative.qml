import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "modules"
import "widgets"
ShellRoot{
 id:h
 property int step:0
 property int phaseIndex:0
 property int ticks:0
 property bool waiting:false
 property real prior:0
 property int keepWeight:0
 property var boundaryMoves:[{id:"left-outer",dx:36,dy:0,gain:36},{id:"left-inner",dx:20,dy:0,gain:20},{id:"right-inner",dx:-22,dy:0,gain:22},{id:"right-outer",dx:-24,dy:0,gain:24},{id:"upper-1",dx:0,dy:15,gain:15},{id:"upper-2",dx:0,dy:-3,gain:-3}]
 TestEvent{id:pointer}
 PanelWindow{
  screen:Quickshell.screens[0];anchors{bottom:true;right:true}
  implicitWidth:70;implicitHeight:70;color:"transparent"
  SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}
 }
 SoulW{id:window;screen:Quickshell.screens[0]}
 function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const m=find(c,name);if(m)return m;}return null;}
 function require(ok,label){if(!ok){console.error("SOUL_PANES_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(item){if(!item)return false;const view=find(window.contentItem,"soulLayoutEditorViewport");if(view&&item.objectName.startsWith("soulLayout"))view.reveal(item);return pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function drag(item,dx,dy){const x=item.width/2,y=item.height/2;
   pointer.mousePress(item,x,y,Qt.LeftButton,Qt.NoModifier,0);
   pointer.mouseMove(item,x+dx,y+dy,0,Qt.LeftButton,Qt.NoModifier);
   pointer.mouseRelease(item,x+dx,y+dy,Qt.LeftButton,Qt.NoModifier,0);}
 function capture(item,name){h.waiting=true;item.grabToImage(img=>{if(!h.require(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;h.waiting=false;h.step++;});}
 Timer{
  interval:220;repeat:true;running:true
  onTriggered:{
   if(++h.ticks>250){h.require(false,"timeout "+h.step);return;}
   if(h.waiting||!dock.buttonItem.alternateArtworkReady)return;
   if(h.step===0){if(h.click(dock.buttonItem))h.step++;return;}
   const get=n=>h.find(window.contentItem,n),work=get("soulWorkspace"),d=window.layoutDraft;
   if(!work)return;
   const pane=id=>get("soulNumberedPane_"+id),rail=id=>get("soulRail_"+id),stack=id=>get("soulPaneStack_"+id),selectPane=id=>h.click(get("soulLayoutPane_"+id)),selectRail=id=>h.click(get("soulLayoutSelectRail_"+id));
   if(h.step===1){
     const l=stack("left-inner"),r=stack("right-inner");
     if(!h.require(d.paneLocation(1)==="left-outer"&&[2,3,7,8,4].every(i=>d.paneLocation(i)==="left-inner")&&[5,6].every(i=>d.paneLocation(i)==="right-inner")
       &&pane(1)&&pane(2)&&pane(3)&&pane(4)&&pane(5)&&pane(6)&&pane(7)&&pane(8)
       &&Math.abs(pane(2).height-l.usableLength*500/1360)<1&&Math.abs(pane(3).height-l.usableLength*250/1360)<1&&Math.abs(pane(4).height-l.usableLength*250/1360)<1
       &&Math.abs(pane(7).height-l.usableLength*200/1360)<1&&pane(3).y<pane(7).y&&pane(7).y<pane(8).y&&pane(8).y<pane(4).y&&Math.abs(pane(8).height-l.usableLength*160/1360)<1
       &&Math.abs(pane(5).height-r.usableLength*.25)<1&&Math.abs(pane(6).height-r.usableLength*.75)<1,
       "exact eight stable numbered panes and 500/250/200/160/250,25/75"))return;
     for(let i=1;i<=4;i++){const line=h.find(pane(1),"soulPaneOneDivider_"+i);if(!h.require(line&&line.x>0&&line.x+line.width<pane(1).width&&Math.abs(line.y+line.height/2-h.find(pane(1),"soulPaneOneContents").sectionStart(i))<1,"Pane 1 inset divider "+i))return;}
     const button=h.find(pane(1),"soulPaneOneButton");if(!h.require(button&&button.visible&&button.width===button.height&&Math.abs(button.mapToItem(h.find(pane(1),"soulPaneOneBodyViewport"),button.width/2,button.height/2).y-h.find(pane(1),"soulPaneOneSection_1").height/2)<1,"one actual centered top-section button"))return;
     pointer.mousePress(button,button.width/2,button.height/2,Qt.LeftButton,Qt.NoModifier,0);if(!h.require(button.pressed,"native specimen press feedback"))return;pointer.mouseRelease(button,button.width/2,button.height/2,Qt.LeftButton,Qt.NoModifier,0);if(!h.require(button.selected&&d.paneButtonOpen(0,0),"native tool stays open on release"))return;
     for(const sec of [2,3,4]){const count=sec===3?4:8;for(let i=1;i<=count;i++)if(!h.require(h.find(pane(1),"soulPaneOneSection_"+sec+"_button_"+i),"actual section button "+sec+"/"+i))return;}
     const square=h.find(pane(1),"soulPaneOneSquareButton_2"),section=h.find(pane(1),"soulPaneOneSectionViewport_5");if(!h.require(square&&h.find(pane(1),"soulPaneOneSquareButton_1")&&square.width===square.height,"two distinct actual square buttons"))return;
     section.reveal(square);pointer.mousePress(square,square.width-2,square.height-2,Qt.LeftButton,Qt.NoModifier,0);if(!h.require(square.pressed,"square ink button actual pointer press"))return;pointer.mouseRelease(square,square.width-2,square.height-2,Qt.LeftButton,Qt.NoModifier,0);if(!h.require(square.selected&&d.colorDraft.activeSlot==="secondary"&&d.paneButtonOpen(0,0)&&button.selected,"ink selection preserves active independent tool"))return;if(!h.require(h.click(square)&&square.selected&&d.colorDraft.activeSlot==="secondary"&&d.paneOneActiveButton==="0:0","repeated ink click retains selected color and tool"))return;
     const group=h.find(pane(1),"soulPaneOneSectionViewport_2"),last=h.find(pane(1),"soulPaneOneSection_2_button_8");
     if(!h.require(last&&last.visible&&!h.find(pane(1),"soulPaneOneContents").needsScroll,"fit-first full group without overflow"))return;
     group.reveal(last);if(!h.require(h.click(last)&&d.paneButtonOpen(1,7),"native last live button without unnecessary scrolling"))return;
     if(!h.require(h.click(button)&&button.selected&&d.paneButtonOpen(0,0)&&!last.selected,"reactivate initial tool before relocation"))return;
     h.capture(get("soulWidgetFrame"),"soul-seven-panes");return;
   }
   if(h.step===2){h.prior=pane(2).height;h.drag(get("soulPaneSplitter_2_3"),0,30);h.step++;return;}
   if(h.step===3){if(!h.require(pane(2).height>h.prior+25&&d.weight(2)+d.weight(3)===750&&d.weight(4)===250,"adjacent split changes only pair"))return;h.prior=pane(5).height;h.drag(get("soulPaneSplitter_5_6"),0,-20);h.step++;return;}
   if(h.step===4){if(!h.require(pane(5).height<h.prior-15&&d.weight(5)+d.weight(6)===1000,"right stack splitter"))return;h.step++;return;}
   if(h.step===5){const move=h.boundaryMoves[h.phaseIndex];if(move.id==="upper-2"&&!d.visibleRail("upper-2")){d.setRailVisible("upper-2",true);return;}h.prior=d.extent(move.id);h.drag(get("soulRailBoundary_"+move.id),move.dx,move.dy);h.step++;return;}
   if(h.step===6){const move=h.boundaryMoves[h.phaseIndex];if(!h.require(Math.abs(d.extent(move.id)-h.prior-move.gain)<=1,"independent boundary "+move.id+" "+d.extent(move.id)))return;
     if(h.phaseIndex===0){const a=h.find(pane(1),"soulPaneOneSection_2_button_1"),b=h.find(pane(1),"soulPaneOneSection_2_button_2");if(!h.require(d.extent("left-outer")>d.extent("left-inner")&&rail("left-inner").width===48&&Math.abs(a.mapToItem(pane(1),0,0).y-b.mapToItem(pane(1),0,0).y)<1&&Math.abs(a.mapToItem(pane(1),0,0).x-b.mapToItem(pane(1),0,0).x)>1,"outer role can exceed inner, untouched neighbor, two-column reflow"))return;}
     h.phaseIndex++;h.step=h.phaseIndex===h.boundaryMoves.length?7:5;return;}
   if(h.step===7){h.capture(get("soulWidgetFrame"),"soul-panes-resized");return;}
   if(h.step===8){if(h.click(get("soulRailTool_settings")))h.step++;return;}
   if(h.step===9){h.keepWeight=d.weight(3);if(selectPane(3)&&h.click(get("soulLayoutPaneVisibility")))h.step++;return;}
   if(h.step===10){if(!h.require(!d.paneVisible(3)&&!pane(3)&&d.paneLocation(3)==="left-inner"&&d.weight(3)===h.keepWeight&&pane(2)&&pane(4),"hide retains pane identity, placement, weight and reflows siblings"))return;if(h.click(get("soulLayoutPaneVisibility")))h.step++;return;}
   if(h.step===11){if(!h.require(d.paneVisible(3)&&pane(3)&&d.weight(3)===h.keepWeight,"show exact pane"))return;if(selectRail("upper-2")&&h.click(get("soulLayoutPlacePane")))h.step++;return;}
   if(h.step===12){if(!h.require(d.paneLocation(3)==="upper-2"&&stack("upper-2").horizontal&&h.find(stack("upper-2"),"soulNumberedPane_3")&&d.weight(3)===h.keepWeight,"move pane to horizontal rail preserves number and weight"))return;
     if(selectPane(4)&&h.click(get("soulLayoutPlacePane")))h.step++;return;}
   if(h.step===13){if(!h.require(d.paneLocation(4)==="upper-2"&&h.find(stack("upper-2"),"soulPaneSplitter_3_4"),"second pane horizontal actual splitter"))return;
     h.prior=pane(3).width;h.drag(get("soulPaneSplitter_3_4"),25,0);h.step++;return;}
   if(h.step===14){if(!h.require(pane(3).width>h.prior+20,"horizontal pane splitter changes width"))return;if(selectRail("right-outer")&&selectPane(1)&&h.click(get("soulLayoutPlacePane")))h.step++;return;}
   if(h.step===15){if(!h.require(d.paneLocation(1)==="right-outer"&&h.find(stack("right-outer"),"soulNumberedPane_1")&&[1,2,3,4].every(i=>h.find(pane(1),"soulPaneOneDivider_"+i))&&h.find(pane(1),"soulPaneOneButton")?.selected&&d.paneButtonOpen(0,0),"Pane 1 four inset dividers move with it"))return;h.capture(get("soulWidgetFrame"),"soul-panes-moved");return;}
   if(h.step===16){if(h.click(get("soulLayoutReset")))h.step++;return;}
   if(h.step===17){if(!h.require(JSON.stringify(d.panePlacements)===JSON.stringify(d.defaultPanePlacements())&&JSON.stringify(d.paneWeights)===JSON.stringify(d.defaultPaneWeights())&&JSON.stringify(d.paneVisibility)===JSON.stringify(d.defaultPaneVisibility())&&JSON.stringify(d.extents)===JSON.stringify(d.defaultExtents()),"exact reset"))return;
     console.info("SOUL_PANES_NATIVE_PASS identities=7 defaults=1 dividers=4 button_groups=1+8+4+8+2 exclusive=1 button_reflow=1 rail_drags=6 vertical_splits=2 horizontal_split=1 hide_show=1 move=3 reset=1 cross_over=1");Qt.quit();}
  }
 }
}
