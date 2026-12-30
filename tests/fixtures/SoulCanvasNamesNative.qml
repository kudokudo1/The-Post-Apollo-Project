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
 function names(){const n=["soulPaneOneButton"];for(const s of [2,3,4])for(let i=1;i<=(s===3?4:8);i++)n.push("soulPaneOneSection_"+s+"_button_"+i);n.push("soulPaneOneSquareButton_1","soulPaneOneSquareButton_2");return n;}
 function visibleBoxes(){return names().map(n=>get(n)).filter(b=>b&&b.visible);}
 function fullyVisible(){const v=get("soulPaneOneBodyViewport");return visibleBoxes().every(b=>{const p=b.mapToItem(v,0,0);return b.width>=16&&b.height>=16&&p.x>=-.1&&p.y>=-.1&&p.x+b.width<=v.width+.1&&p.y+b.height<=v.height+.1;});}
 TestEvent{id:pointer}
 TestCase{id:tester;when:false}
 PanelWindow{
  screen:Quickshell.screens[0];anchors{bottom:true;right:true}
  implicitWidth:70;implicitHeight:70;color:"transparent"
  SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}
 }
 SoulW{id:window;screen:Quickshell.screens[0]}
 function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const m=find(c,name);if(m)return m;}return null;}
 function get(name){return find(window.contentItem,name);}
 function require(ok,label){if(!ok){console.error("SOUL_NAMES_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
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
      const tab=h.get("soulArtboardTab_square-1");h.snapshot=JSON.stringify({board:a.selectedBoard,camera:[a.cameraX,a.cameraY,a.zoom]});
      tester.mouseDoubleClickSequence(tab,tab.width/2,tab.height/2,Qt.LeftButton,Qt.NoModifier,0);h.step++;return;}
   if(h.step===2){
      const input=h.get("soulArtboardTabRename_square-1");
      if(!h.require(input&&input.visible&&input.activeFocus,"actual double click activates inline name input"))return;
      input.selectAll();input.insert(0,"Night Sky");input.remove(9,input.length);if(!h.require(input.commit(),"focused native input commit"))return;
      h.step++;return;}
   if(h.step===3){
      if(!h.require(a.label("square-1")==="Night Sky"&&a.selectedId==="square-1"&&h.get("soulArtboardTab_square-1").labelText==="Night Sky","focused inline commit changes actual stable tab name"))return;
      const before=JSON.parse(h.snapshot);if(!h.require(a.selectedBoard.x===before.board.x&&a.selectedBoard.y===before.board.y&&a.selectedBoard.size===before.board.size&&JSON.stringify([a.cameraX,a.cameraY,a.zoom])===JSON.stringify(before.camera),"rename preserves board geometry and camera"))return;
      const tab=h.get("soulArtboardTab_square-1");tester.mouseDoubleClickSequence(tab,tab.width/2,tab.height/2,Qt.LeftButton,Qt.NoModifier,0);h.step++;return;}
   if(h.step===4){
      const input=h.get("soulArtboardTabRename_square-1");if(!h.require(input.visible,"second inline edit"))return;input.remove(0,input.length);input.insert(0,"Canceled");input.cancel();h.step++;return;}
   if(h.step===5){
      if(!h.require(a.label("square-1")==="Night Sky"&&!h.get("soulArtboardTabRename_square-1").visible,"inline cancel leaves name and window unchanged"))return;
      if(h.click(h.get("soulRailTool_artboard")))h.step++;return;}
   if(h.step===6){h.step=60;h.capture(h.get("soulWidgetFrame"),"soul-canvas-command-menu");return;}
   if(h.step===61){
      const input=h.get("soulArtboardNewName"),menu=h.get("soulCanvasDocumentMenu");if(!h.require(input&&menu&&menu.rows.length===19&&h.get("soulCanvasCommand_new").interactive&&h.get("soulCanvasCommand_save").interactive&&h.get("soulCanvasCommand_export").interactive&&!h.get("soulCanvasCommand_export-layer").interactive&&h.get("soulCanvasSubmenuArrow_recent").text==="⮞"&&h.click(input),"actual Canvas menu order, existing directional glyph, unavailable command and New name input"))return;
      input.insert(0,"Night Sky");if(h.click(h.get("soulCanvasCommand_new")))h.step=62;return;}
   if(h.step===62){if(h.click(h.get("soulNewOkay")))h.step=7;return;}
   if(h.step===7){
      if(!h.require(a.selectedId==="square-2"&&a.label("square-2")==="Night Sky"&&a.board("square-1").id!==a.board("square-2").id,"duplicate label preserves distinct stable IDs"))return;
      if(h.click(h.get("soulCanvasCommand_close")))h.step++;return;}
   if(h.step===8){
      const reopen=h.get("soulArtboardReopen_square-2");if(!h.require(reopen&&reopen.labelText==="REOPEN Night Sky"&&h.click(reopen),"manager displays actual closed name"))return;h.step++;return;}
   if(h.step===9){
      if(!h.require(a.selectedId==="square-2"&&a.label("square-2")==="Night Sky"&&a.label("square-1")==="Night Sky"&&!a.rename("square-2","bad\nname")&&a.label("square-2")==="Night Sky","actual reopen preserves name and invalid plain name refused"))return;
      if(h.click(h.get("soulArtboardControlsClose")))h.step++;return;}
   if(h.step===10){h.capture(h.get("soulWidgetFrame"),"soul-artboard-names");return;}
   if(h.step===11){console.info("SOUL_NAMES_NATIVE_PASS double_click=2 rename=1 cancel=1 named_create=1 duplicate_id=1 command_menu=1 close_reopen=1 invalid_refused=1");Qt.quit();}
  }
 }
}
