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
 property real originalPaneHeight:0
 function names(){const n=["soulPaneOneButton"];for(const s of [2,3,4])for(let i=1;i<=(s===3?4:8);i++)n.push("soulPaneOneSection_"+s+"_button_"+i);n.push("soulPaneOneSquareButton_1","soulPaneOneSquareButton_2");return n;}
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
 function require(ok,label){if(!ok){console.error("SOUL_PANE6_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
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
   if(h.step===1){d.setExtent("right-inner",106);h.step=90;return;}
   if(h.step===90){const left=h.get("soulPane6Choice_1"),right=h.get("soulPane6Choice_2"),slider=h.get("soulPane6OpacitySlider");if(!h.require(left&&right&&slider&&right.width>=54&&right.width>=left.width*2&&slider.width>=30&&slider.mapToItem(work,0,0).y>right.mapToItem(work,0,right.height).y,"narrow two-row layout retains readable blend and usable opacity"))return;h.capture(h.get("soulWidgetFrame"),"soul-pane6-blend-narrow");return;}
   if(h.step===91){d.setExtent("right-inner",160);h.step=100;return;}
   if(h.step===100){
      if(!h.require(m(6,1).labelText==="Layer"&&m(3,1).labelText==="Wheel"&&m(3,2).labelText==="Slider"&&m(4,1).labelText==="Color Set"&&m(4,2).labelText==="Color History"&&m(5,1).labelText==="Navigation","stable named pane modes"))return;
      const left=h.get("soulPane6Choice_1"),right=h.get("soulPane6Choice_2"),slider=h.get("soulPane6OpacitySlider"),handle=h.find(slider,"selectorHorizontalThumb");
      if(!h.require(left&&right&&left.width<right.width&&left.y===right.y&&left.width===24&&right.width>=48&&slider.width>=24&&slider&&Math.abs(left.mapToItem(work,0,left.height/2).y-slider.mapToItem(work,0,slider.height/2).y)<1&&slider.mapToItem(work,0,0).x>right.mapToItem(work,right.width,0).x&&slider.minimumValue===0&&slider.maximumValue===100&&slider.nativeHorizontalStep&&slider.horizontalHandlePaintWidthScale===.45&&handle.width>0&&handle.height>0&&(a.selectedBoard?.guideOpacity??40)===40&&slider.currentValue===100&&d.activeStroke.opacity===100,"real asymmetric dropdown pair and independent shared thin-handle opacity"))return;
      if(!h.require(h.click(left)&&left.popup.visible,"first native dropdown opens"))return;
      const opt=h.find(left.popup.contentItem,"soulLayerTagOption_red");if(!h.require(opt&&h.click(opt)&&a.selectedLayer(a.selectedBoard).tagId==="red"&&(a.selectedLayer(a.selectedBoard).blendMode??"normal")==="normal","first actual layer tag isolated"))return;
      if(h.click(right))h.step=2;return;
   }
   if(h.step===2){
      const right=h.get("soulPane6Choice_2"),opt=h.find(right.popup.contentItem,"soulBlendOption_multiply");
      if(!h.require(opt&&h.click(opt)&&a.selectedLayer(a.selectedBoard).tagId==="red"&&a.selectedLayer(a.selectedBoard).blendMode==="multiply","second actual dropdown stays independent"))return;
      const slider=h.get("soulPane6OpacitySlider");
      if(h.click(slider,slider.width*.50,slider.height/2))h.step++;return;
   }
   if(h.step===3){
      const v=a.selectedLayer(a.selectedBoard).opacity;if(!h.require(v>10&&v<90&&h.get("soulPane6OpacityReadback").text===v+"%"&&d.activeStroke.opacity===100&&(a.selectedBoard?.guideOpacity??40)===40,"actual slider and numeric readback independent of stroke opacity"))return;
      const read=h.get("soulPane6OpacityReadback"),up=h.get("soulPane6OpacityArrow_up"),down=h.get("soulPane6OpacityArrow_down"),z=a.zoom;
      if(!h.require(read.mapToItem(work,0,0).x>h.get("soulPane6OpacitySlider").mapToItem(work,0,0).x&&h.click(up)&&a.selectedLayer(a.selectedBoard).opacity===v+1&&(a.selectedBoard?.guideOpacity??40)===40&&h.click(down)&&a.selectedLayer(a.selectedBoard).opacity===v&&(a.selectedBoard?.guideOpacity??40)===40,"actual numeric right and both arrows"))return;
      pointer.mouseWheel(read,read.width/2,read.height/2,Qt.NoButton,Qt.NoModifier,0,120,0);
      if(!h.require(a.selectedLayer(a.selectedBoard).opacity===v+1&&(a.selectedBoard?.guideOpacity??40)===40&&a.zoom===z,"numeric wheel exact increment, no canvas zoom"))return;
      for(let i=1;i<=5;i++)if(!h.require(h.get("soulPane6LowerButton_"+i)?.visible,"actual lower button "+i))return;
      for(let i=3;i<=5;i++)if(!h.require(h.get("soulPane6Choice_"+i)?.visible,"actual lower dropdown "+i))return;
      const choice=h.get("soulPane6Choice_5");if(!h.require(h.click(choice)&&choice.popup.visible&&h.click(h.find(choice.popup.contentItem,"soulPane6Choice_5Option_3"))&&d.pane6Choices[4]===3,"actual last dropdown independent"))return;
      const solitary=h.get("soulNew8BitLayer"),binary=h.get("soulNew1BitLayer");if(!h.require(solitary&&solitary.visible&&binary&&binary.visible&&solitary.label==="8"&&binary.label==="1","direct coverage layer buttons"))return;
      for(let i=1;i<=8;i++)if(!h.require(h.get("soulPane6SecondRight_"+i)?.visible,"second row right button "+i))return;
      if(!h.require(h.get("soulPane6SecondRight_2").mapToItem(work,0,0).x<solitary.mapToItem(work,0,0).x&&binary.mapToItem(work,0,0).x>solitary.mapToItem(work,0,0).x&&h.get("soulPane6SecondRight_3").mapToItem(work,0,0).x>binary.mapToItem(work,0,0).x&&h.get("soulPane6SecondRight_4").mapToItem(work,0,0).y<h.get("soulPane6ListHost").mapToItem(work,0,0).y&&h.get("soulPane6SecondRight_1").mapToItem(work,0,0).y>h.get("soulPane6ListHost").mapToItem(work,0,h.get("soulPane6ListHost").height).y,"creation group pinned below list, upper actions retained above"))return;
      h.oldTop=a.selectedLayer(a.selectedBoard).opacity;for(let i=0;i<12;i++)a.addLayer();if(h.click(m(6,3)))h.step++;return;
   }
   if(h.step===4){if(!h.require(!h.get("soulPane6ModeOne")&&d.paneMode(6)===3,"controls are scoped to actual Mode1"))return;if(h.click(m(6,1)))h.step++;return;}
   if(h.step===5){h.originalPaneHeight=pane(6).height;d.setPaneExtent(6,Math.floor(h.originalPaneHeight)-60);h.step=50;return;}
   if(h.step===50){h.capture(h.get("soulWidgetFrame"),"soul-pane6-compact");return;}
   if(h.step===51){if(!h.require((a.selectedBoard?.guideOpacity??40)===40&&a.selectedLayer(a.selectedBoard).opacity===100&&a.selectedLayer(a.selectedBoard).tagId==="none"&&(a.selectedLayer(a.selectedBoard).blendMode??"normal")==="normal"&&h.get("soulPane6Choice_1").currentIndex===0&&h.get("soulPane6Choice_2").currentIndex===0,"mode return retains state"))return;
      if(!h.require(a.selectLayer("layer-1")&&a.selectedLayer(a.selectedBoard).tagId==="red"&&a.selectedLayer(a.selectedBoard).blendMode==="multiply"&&a.selectedLayer(a.selectedBoard).opacity===h.oldTop&&a.selectLayer("layer-13"),"per-layer tag retained on mode return"))return;
      const list=h.get("soulPane6List"),bar=h.get("soulPane6ListScrollbar"),host=h.get("soulPane6ListHost");
      if(!h.require(list&&host.overflow&&host.reserve&&bar&&bar.handleStyle==="star","actual overflow list and reserved Star gutter"))return;
      h.snapshot=h.get("soulPane6Choice_1").mapToItem(work,0,0).y;
      if(!h.require(h.click(bar,bar.width/2,bar.height-1)&&list.contentY>0,"native list scrollbar endpoint"))return;h.step=6;return;}
   if(h.step===6){
      const row=h.get("soulLayerEntry_layer-1");if(!h.require(row&&row.mapToItem(h.get("soulPane6List"),0,0).y>=0&&h.click(row)&&a.selectedLayer(a.selectedBoard).id==="layer-1"&&h.get("soulPane6Choice_1").mapToItem(work,0,0).y===h.snapshot,"actual bottommost layer selected after scrolling; pinned header does not scroll"))return;
      for(const l of a.layerList(a.selectedBoard).slice(1))a.deleteEmptyLayer(l.id);d.setExtent("right-inner",220);d.setPaneExtent(6,Math.floor(h.originalPaneHeight));h.step++;return;}
   if(h.step===7){
      const host=h.get("soulPane6ListHost"),list=h.get("soulPane6List");
      if(!h.require(!host.overflow&&!host.reserve&&list.width===host.width,"overflow-only mode reclaims real width when fit"))return;
      if(h.click(h.get("soulRailTool_settings")))h.step++;return;}
   if(h.step===8){
      const b=h.get("soulPane6ListScrollbarMode_always"),v=h.get("soulLayoutEditorViewport");v.reveal(b);if(h.click(b))h.step++;return;}
   if(h.step===9){
      const host=h.get("soulPane6ListHost"),list=h.get("soulPane6List"),bar=h.get("soulPane6ListScrollbar");
      if(!h.require(d.pane6ListScrollbarMode==="always"&&host.reserve&&list.width<host.width&&bar.visibilityMode==="persistent","actual Settings always reserves persistent gutter"))return;
      const b=h.get("soulPane6ListScrollbarMode_fade"),v=h.get("soulLayoutEditorViewport");v.reveal(b);if(h.click(b))h.step++;return;}
   if(h.step===10){
      const host=h.get("soulPane6ListHost"),bar=h.get("soulPane6ListScrollbar");
      if(!h.require(d.pane6ListScrollbarMode==="fade"&&host.reserve&&bar.visibilityMode==="reveal","actual Settings fade reserves but reveals on interaction"))return;
      if(h.click(h.get("soulRailTool_settings")))h.step++;return;}
   if(h.step===11){h.capture(h.get("soulWidgetFrame"),"soul-pane6-controls");return;}
   if(h.step===12){if(!h.require(a.setSkyGuide("checker"),"active canvas checker guide"))return;h.step=120;return;}
   if(h.step===120){const tr=h.get("soulPane6OpacityGuideTrack"),s=h.get("soulPane6OpacitySlider"),guide=h.get("soulArtboardTransparencyPreview");if(!h.require(tr&&tr.mode.mode==="checker"&&guide&&h.click(s,1,s.height/2)&&guide.opacity===1&&guide.guideCoverage===40&&a.selectedLayer(a.selectedBoard).opacity===0,"actual pane6 zero changes only selected layer opacity, not guide coverage"))return;h.step=121;return;}
   if(h.step===121){h.capture(h.get("soulPane6OpacityGuideTrack"),"soul-opacity-checker-track");return;}
   if(h.step===122){const s=h.get("soulPane6OpacitySlider");if(!h.require(h.click(s,s.width-1,s.height/2)&&h.get("soulArtboardTransparencyPreview").opacity===1&&h.get("soulArtboardTransparencyPreview").guideCoverage===40&&a.selectedLayer(a.selectedBoard).opacity===100&&a.setGuideOpacity(100)&&a.exportSnapshot(a.selectedId).guideOpacity===100,"layer full opacity leaves guide alone; explicit guide setting independently saved"))return;if(!h.require(a.setSkyGuide("random"),"restore guide mode"))return;h.step=123;return;}
   if(h.step===123){h.capture(h.get("soulPane6OpacityGuideTrack"),"soul-opacity-random-track");return;}
   if(h.step===124){a.setSkyGuide("fixed",0,0,"2026-12-30T00:00:00");h.step++;return;}
   if(h.step===125){const tr=h.get("soulPane6OpacityGuideTrack"),reader=h.get("soulAstroGuideReader");if(!reader||reader.pending||reader.stars.length<100||reader.receiptKey!==reader.key)return;if(!h.require(tr.mode.mode==="fixed"&&JSON.stringify(tr.stars)===JSON.stringify(reader.stars),"track same actual fixed AstroTerm receipt"))return;h.capture(tr,"soul-opacity-fixed-track");return;}
   if(h.step===126){a.setSkyGuide("live",0,0,new Date().toISOString().slice(0,19));h.step++;return;}
   if(h.step===127){const tr=h.get("soulPane6OpacityGuideTrack"),reader=h.get("soulAstroGuideReader");if(!reader||reader.pending||reader.stars.length<100||reader.receiptKey!==reader.key)return;if(!h.require(tr.mode.mode==="live"&&JSON.stringify(tr.stars)===JSON.stringify(reader.stars),"track same actual live AstroTerm receipt"))return;h.capture(tr,"soul-opacity-live-track");return;}
   if(h.step===128){a.setSkyGuide("random");a.setGuideOpacity(37);const id=a.selectedId; if(!h.require(a.exportSnapshot(id).guideOpacity===37&&a.spawn(500,400,120,"Independent")&&(a.selectedBoard.guideOpacity??40)===40&&a.select(id)&&a.selectedBoard.guideOpacity===37&&d.activeStroke.opacity===100,"per-board guide opacity independent and exact archive snapshot"))return;h.step=130;return;}
   if(h.step===130){const c=h.get("soulPane6Choice_1");if(!h.require(c&&h.click(c)&&c.popup.visible,"actual custom tag dropdown"))return;h.find(c.popup.contentItem,c.objectName+"Options").positionViewAtEnd();h.step=131;return;}
   if(h.step===131){const c=h.get("soulPane6Choice_1"),option=h.find(c.popup.contentItem,"soulLayerTagOption_new");if(!h.require(option&&h.click(option),"actual custom tag choice"))return;h.step=140;return;}
   if(h.step===140){const c=h.get("soulPane6Choice_1");if(!h.require(c.customTagPopup.visible,"actual custom tag form"))return;h.find(c.customTagPopup.contentItem,"soulCustomLayerTagName").text="Ocean";h.find(c.customTagPopup.contentItem,"soulCustomLayerTagHex").text="#123456";const save=h.find(c.customTagPopup.contentItem,"soulCustomLayerTagSave");if(h.click(save))h.step=132;return;}
   if(h.step===132){const old=a.selectedLayer(a.selectedBoard);if(!h.require(old.tagId==="tag-1"&&a.layerTag(a.selectedBoard,old).hex==="#123456"&&a.selectedBoard.layerTags.length===1&&h.click(h.get("soulPane6SecondRight_1")),"custom tag saved and actual second layer added"))return;h.step++;return;}
   if(h.step===133){const c=h.get("soulPane6Choice_1");if(!h.require(a.selectedLayer(a.selectedBoard).tagId==="none"&&h.click(c),"new layer independent tag"))return;h.find(c.popup.contentItem,c.objectName+"Options").positionViewAtEnd();h.step++;return;}
   if(h.step===134){const c=h.get("soulPane6Choice_1"),option=h.find(c.popup.contentItem,"soulLayerTagOption_tag-1");if(!h.require(option&&h.click(option)&&a.selectedLayer(a.selectedBoard).tagId==="tag-1"&&a.selectedBoard.layerTags.length===1,"reuse exact custom tag"))return;const id=a.selectedLayer(a.selectedBoard).id,row=h.get("soulLayerActive_"+id);if(!h.require(row&&row.labelText==="✎﹏"&&row.customArtwork,"active layer check mark"))return;pointer.mouseClick(row,row.width/2,row.height/2,Qt.RightButton,Qt.NoModifier,0);h.step++;return;}
   if(h.step===135){const id=a.selectedLayer(a.selectedBoard).id,menu=h.get("soulLayerActive_"+id).contextMenu,action=h.find(menu.contentItem,"soulLayerLockAction_"+id);if(!h.require(menu?.visible&&action&&h.click(action),"actual context Lock"))return;h.step++;return;}
   if(h.step===136){const l=a.selectedLayer(a.selectedBoard),row=h.get("soulLayerActive_"+l.id);if(!h.require(l.locked===true&&row.labelText===""&&!a.beginStroke(10,10,"#ff0000",10,100)&&h.get("soulLayerVisibility_"+l.id).selected&&h.click(h.get("soulLayerVisibility_"+l.id)),"locked write refused, actual visibility toggle"))return;h.step=142;return;}
   if(h.step===142){const l=a.selectedLayer(a.selectedBoard),v=h.get("soulLayerVisibility_"+l.id);if(!h.require(!l.visible&&!v.selected&&h.click(v),"hidden row actual off style, unlock not required"))return;h.step=143;return;}
   if(h.step===143){const l=a.selectedLayer(a.selectedBoard),v=h.get("soulLayerVisibility_"+l.id);if(!h.require(l.visible&&v.selected,"visible row actual selected style"))return;h.step=145;h.capture(h.get("soulWidgetFrame"),"soul-layer-locked-tag");return;}
   if(h.step===146){h.step=141;return;}
   if(h.step===141){const row=h.get("soulLayerActive_"+a.selectedLayer(a.selectedBoard).id);pointer.mouseClick(row,row.width/2,row.height/2,Qt.RightButton,Qt.NoModifier,0);h.step=137;return;}
   if(h.step===137){const id=a.selectedLayer(a.selectedBoard).id;if(!h.require(h.click(h.find(h.get("soulLayerActive_"+id).contextMenu.contentItem,"soulLayerLockAction_"+id)),"actual context Unlock"))return;h.step++;return;}
   if(h.step===138){const l=a.selectedLayer(a.selectedBoard);if(!h.require(!l.locked&&a.beginStroke(10,10,"#ff0000",10,100),"unlock allows exact write"))return;a.cancelStroke();h.capture(h.get("soulWidgetFrame"),"soul-layer-tag-lock");return;}
   if(h.step===139){console.info("SOUL_PANE6_NATIVE_PASS tags=2 custom_reuse=1 lock_context=1 active_check=1 opacity=1 arrows=2 wheel=1 lower_buttons=14 mode_scope=1 pinned_header=1 actual_list=1 scrollbar_modes=3");Qt.quit();}
  }
 }
}
