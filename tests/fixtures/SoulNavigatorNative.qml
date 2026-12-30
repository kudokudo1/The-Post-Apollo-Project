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
 property int liveReceiptRetries:0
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
 function require(ok,label){if(!ok){console.error("SOUL_NAVIGATOR_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(item,x,y){if(!item)return false;const view=get("soulLayoutEditorViewport");if(view&&(item.objectName.startsWith("soulLayout")||item.objectName.startsWith("soulTabs")))view.reveal(item);return pointer.mouseClick(item,x??item.width/2,y??item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function capture(item,name){h.waiting=true;item.grabToImage(img=>{if(!h.require(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;h.waiting=false;h.step++;});}
 Timer{
  interval:250;repeat:true;running:true
  onTriggered:{
   if(++h.ticks>200){const reader=h.get("soulAstroGuideReader");h.require(false,"timeout "+h.step+" receipt="+(reader?.notice??"unavailable")+" stars="+(reader?.stars?.length??0)+" matched="+(reader?.receiptKey===reader?.key));return;}
   if(h.waiting||!dock.buttonItem.alternateArtworkReady)return;
   if(h.step===0){if(h.click(dock.buttonItem))h.step++;return;}
   const work=h.get("soulWorkspace"),d=window.layoutDraft,a=window.artboardDraft,tabBar=h.get("soulArtboardTabs"),area=h.get("soulWorkspaceViewportArea");
   if(!work||!tabBar)return;
   const pane=id=>h.get("soulNumberedPane_"+id),m=(id,n)=>h.get("soulPane"+id+"Mode_"+n);
   if(h.step===1){
      const nav=h.get("soulPane5Navigator"),mini=h.get("soulPane5NavigatorBoard"),rect=h.get("soulPane5NavigatorVisible"),view=h.get("soulWorkspaceViewport");
      if(!h.require(nav&&mini&&rect&&h.get("soulNavigatorGuide")?.seed===a.selectedBoard.skySeed&&nav.fullyVisible&&rect.width===mini.width&&rect.height===mini.height&&nav.board.id==="square-1","actual initial artboard fits complete navigator"))return;
      a.setDocumentExtent("width",8000);a.setDocumentExtent("height",8000);a.resizeSelected(1600);view.setPan(100,100);
      h.step++;return;
   }
   if(h.step===2){
      const nav=h.get("soulPane5Navigator"),mini=h.get("soulPane5NavigatorBoard"),rect=h.get("soulPane5NavigatorVisible"),view=h.get("soulWorkspaceViewport"),board=a.selectedBoard;
      view.zoomCenter(2);view.setPan(board.x+200,board.y+300);h.snapshot=JSON.stringify(a.boards);h.step++;return;
   }
   if(h.step===3){
      const nav=h.get("soulPane5Navigator"),mini=h.get("soulPane5NavigatorBoard"),rect=h.get("soulPane5NavigatorVisible"),view=h.get("soulWorkspaceViewport"),board=a.selectedBoard;
      const p=view.logicalAt(0,0),q=view.logicalAt(view.width,view.height);
      if(!h.require(nav.intersects&&!nav.fullyVisible&&rect.visible&&Math.abs(rect.x/mini.width-(p.x-board.x)/board.size)<.001&&Math.abs(rect.y/mini.height-(p.y-board.y)/board.size)<.001&&Math.abs(rect.width/mini.width-(q.x-p.x)/board.size)<.001&&Math.abs(rect.height/mini.height-(q.y-p.y)/board.size)<.001&&JSON.stringify(a.boards)===h.snapshot,"exact logical partial viewport mapped into miniature, no document change"))return;
      h.capture(h.get("soulWidgetFrame"),"soul-navigator-partial");return;
   }
   if(h.step===4){
      const view=h.get("soulWorkspaceViewport");view.setPan(6000,6000);h.step++;return;
   }
   if(h.step===5){
      const nav=h.get("soulPane5Navigator"),rect=h.get("soulPane5NavigatorVisible");
      if(!h.require(!nav.intersects&&!rect.visible&&h.get("soulPane5NavigatorPan").text==="OUTSIDE","outside active board correctly no fake rectangle"))return;
      const view=h.get("soulWorkspaceViewport");view.centerSelected();h.step++;return;
   }
   if(h.step===6){if(!h.require(h.get("soulPane5Navigator").intersects,"camera pan updates navigator live"))return;
      if(h.click(m(5,2)))h.step++;return;}
   if(h.step===7){if(!h.require(!h.get("soulPane5Navigator")&&d.paneMode(5)===2,"navigator scoped mode 1"))return;if(h.click(m(5,1)))h.step++;return;}
   if(h.step===8){if(!h.require(h.get("soulPane5Navigator").intersects,"mode return same owner"))return;
      if(h.click(h.get("soulRailTool_artboard")))h.step++;return;}
   if(h.step===9){if(h.click(h.get("soulArtboardNew")))h.step++;return;}
   if(h.step===10){const nav=h.get("soulPane5Navigator");if(!h.require(nav.board.id==="square-2"&&nav.fullyVisible,"new actual selected board and independent camera sync"))return;
      if(h.click(h.get("soulArtboardControlsClose")))h.step++;return;}
   if(h.step===11){d.setExtent("right-inner",170);h.step++;return;}
   if(h.step===12){const nav=h.get("soulPane5Navigator"),mini=h.get("soulPane5NavigatorBoard"),rect=h.get("soulPane5NavigatorVisible");if(!h.require(mini.width===mini.height&&rect.width===mini.width&&rect.height===mini.height,"actual wider pane maintains aspect and fit"))return;h.capture(h.get("soulWidgetFrame"),"soul-navigator-fit");return;}
   if(h.step===13){
      const view=h.get("soulWorkspaceViewport");h.oldTop=view.zoom;h.snapshot=JSON.stringify(a.boards);
      pointer.mouseWheel(view,view.width/2,view.height/2,Qt.NoButton,Qt.NoModifier,0,120,0);h.step++;return;
   }
   if(h.step===14){
      const view=h.get("soulWorkspaceViewport");
      if(!h.require(view.zoom>h.oldTop&&JSON.stringify(a.boards)===h.snapshot&&h.get("soulPane5Navigator").intersects,"native wheel zoom reaches same navigator without document write"))return;
      a.setGuideOpacity(37);h.step=140;return;
   }
   if(h.step===140){h.capture(h.get("soulNavigatorGuide"),"soul-navigator-random-guide");return;}
   if(h.step===141){a.setSkyGuide("checker");a.setGuideOpacity(37);h.step++;return;}
   if(h.step===142){const mini=h.get("soulNavigatorGuide"),main=h.get("soulArtboardTransparencyPreview");if(!h.require(mini.mode.mode==="checker"&&mini.opacity===1&&main.opacity===1&&mini.guideCoverage===37&&main.guideCoverage===37,"exact active guide mode and intensity mirrored"))return;h.capture(mini,"soul-navigator-checker-guide");return;}
   if(h.step===143){a.setGuideOpacity(37);a.setSkyGuide("fixed",0,0,"2026-12-30T00:00:00");h.step++;return;}
   if(h.step===144){const mini=h.get("soulNavigatorGuide"),view=h.get("soulWorkspaceViewport"),reader=h.get("soulAstroGuideReader");if(reader.pending||reader.receiptKey!==reader.key||reader.stars.length<100)return;if(!h.require(JSON.stringify(mini.stars)===JSON.stringify(view.guideStars),"miniature uses identical actual fixed star receipt"))return;h.capture(mini,"soul-navigator-fixed-guide");return;}
   if(h.step===145){a.setSkyGuide("live",0,0,new Date().toISOString().slice(0,19));h.step++;return;}
   if(h.step===146){const mini=h.get("soulNavigatorGuide"),view=h.get("soulWorkspaceViewport"),reader=h.get("soulAstroGuideReader");if(reader.pending)return;if(reader.receiptKey!==reader.key||reader.stars.length<100){if(reader.notice&&reader.notice!=="SAMPLING LOCAL ASTROTERM"&&h.liveReceiptRetries<2){h.liveReceiptRetries++;console.warn("SOUL_NAVIGATOR_LIVE_RETRY",reader.notice,"stars",reader.stars.length);reader.refresh();}return;}if(!h.require(JSON.stringify(mini.stars)===JSON.stringify(view.guideStars)&&mini.mode.mode==="live","miniature uses identical actual live receipt"))return;h.capture(mini,"soul-navigator-live-guide");return;}
   if(h.step===147){const old=a.selectedId;if(!h.require(a.spawnCanvas(500,500,200,100,{dpi:96,unit:"px",colorExpression:"RGB",project:1,paperColor:"#ffffff"},"White Paper")&&a.selectedId!==old,"new real paper board"))return;h.step++;return;}
   if(h.step===148){const paper=h.get("soulNavigatorPaper"),mini=h.get("soulNavigatorGuide");if(!h.require(paper.visible&&!mini.visible&&String(paper.color)==="#ffffff","actual white paper and no transparency guide"))return;h.capture(paper,"soul-navigator-white-paper");return;}
   if(h.step===149){if(!h.require(d.movePane(5,"left-inner",0),"relocate existing pane through same layout owner"))return;h.step=15;return;}
   if(h.step===15){
      const nav=h.get("soulPane5Navigator");
      if(!h.require(nav&&nav.intersects&&d.paneLocation(5)==="left-inner"&&h.get("soulPane6Mode_1"),"relocated navigator retains live camera and newer Pane 6"))return;
      console.info("SOUL_NAVIGATOR_NATIVE_PASS actual_bounds=1 partial=1 fit=2 outside=1 zoom=1 wheel=1 pan=1 mode=1 tab=1 resize=1 relocated=1 no_doc_write=1");Qt.quit();
   }
  }
 }
}
