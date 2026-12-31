import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "modules"
import "widgets"
import "components"
ShellRoot{
 id:h
 property int phase:0
 property int index:0
 property int sizeIndex:0
 property int ticks:0
 property bool waiting:false
 property var snapshot:null
 property var ordinarySize:null
 readonly property var menus:[
  {tool:"pen",panel:"soulPenPanel",back:"soulPenClose"},
  {tool:"view",panel:"soulViewPanel",back:"soulViewBack"},
  {tool:"selection",panel:"soulSelectionPanel",back:"soulSelectionBack"},
  {tool:"artboard",panel:"soulArtboardControls",back:"soulArtboardControlsClose"},
  {tool:"settings",panel:"soulLayoutEditor",back:"soulLayoutDone"},
  {tool:"help",panel:"soulHelpPanel",back:"soulHelpBack"}]
 PanelWindow{screen:Quickshell.screens[0];anchors{bottom:true;right:true} implicitWidth:70;implicitHeight:70;color:"transparent";SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}}
 SoulW{id:window;screen:Quickshell.screens[0];implicitWidth:h.sizeIndex===0?580:panelWidth+2*gutter;implicitHeight:h.sizeIndex===0?420:panelHeight+2*gutter}
 Item{parent:window.contentItem;visible:false;TestEvent{id:pointer}}
 function find(item,name){if(!item)return null;if(item.objectName===name&&item.visible)return item;for(const c of item.children||[]){const m=find(c,name);if(m)return m;}return null;}
 function get(name){return find(window.contentItem,name);}
 function check(ok,label){if(!ok){console.error("SOUL_MENU_FAMILY_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(item){return item&&pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function capture(panel,name){h.waiting=true;panel.grabToImage(img=>{if(!h.check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;h.waiting=false;h.phase++;});}
 function docState(){const a=window.artboardDraft;return JSON.stringify({boards:a.boards,selected:a.selectedId,x:a.cameraX,y:a.cameraY,zoom:a.zoom});}
 Timer{
  interval:200;repeat:true;running:true
  onTriggered:{
   if(++h.ticks>250){h.check(false,"timeout "+[h.phase,h.index,h.sizeIndex]);return;}
   if(h.waiting||!dock.buttonItem.alternateArtworkReady)return;
   if(h.phase===0){if(h.click(dock.buttonItem)){h.phase=1;}return;}
   if(h.phase===1){if(!window.menuOpen||!h.get("soulWorkspace"))return;window.requestSizeTick(h.sizeIndex===0?0:100);h.phase=2;return;}
   const m=h.menus[h.index],area=h.get("soulWorkspaceViewportArea"),viewport=h.get("soulWorkspaceViewport");
   if(h.phase===2){if(!h.check(!h.get("soulRailTool_workspace"),"retired WK absent in actual toolbar"))return;h.snapshot=h.docState();if(h.click(h.get("soulRailTool_"+m.tool)))h.phase=3;return;}
   if(h.phase===3){const panel=h.get(m.panel),back=h.get(m.back);if(!panel||!back)return;
     // Last menu's X is at the same physical point. Move the real pointer
     // to the heading before measuring the next button's idle state.
     const pos=panel.mapToItem(window.contentItem,8,10);
     pointer.mouseMove(window.contentItem,pos.x,pos.y,0,Qt.NoButton,Qt.NoModifier);
     h.phase=31;return;}
   if(h.phase===31){const panel=h.get(m.panel),back=h.get(m.back);if(!panel||!back)return;
     const frame=h.find(panel,"soulMenuFrame"),body=h.find(panel,"soulMenuBody"),at=panel.mapToItem(area,0,0),b=back.mapToItem(panel,0,0);
     const size=[panel.width,panel.height];
     if(h.index===0)h.ordinarySize=size;
     if(!h.check(frame&&body&&back.label==="\u0F12\uFE0E"&&!back.destructive&&back.accentColor===Colors.red
       &&back.contentGlowColor===Colors.red&&h.find(back,"closePrismRim")
       &&back.idleBorderWidth===1&&back.width===24*17/16&&back.height===24
       &&back.fillColor===Colors.black&&back.foregroundColor===Colors.white&&b.x>=0&&b.y>=0&&b.x+back.width<=panel.width&&b.y+back.height<body.y
       &&at.x===4&&at.y===4&&size[0]===h.ordinarySize[0]&&size[1]===h.ordinarySize[1]
       &&panel.width<=area.width-8&&panel.height<=area.height-8&&viewport.visible
       &&h.get("soulWorkspaceVerticalBar").flickable===viewport,"ordinary frame/back/gutter "+m.tool+" "+JSON.stringify({size,at,body:[body?.x,body?.y,body?.width,body?.height],area:[area.width,area.height]})))return;
     if(!h.check(h.docState()===h.snapshot,"menu opening preserves artwork/camera "+m.tool))return;
     h.phase=3;h.capture(panel,(h.sizeIndex===0?"compact-":"wide-")+m.tool);return;}
   if(h.phase===4){
     const back=h.get(m.back);
     if(!back)return;
     if(m.tool==="settings"){const scroll=h.get("soulLayoutEditorViewport"),bar=h.get("soulSettingsInternalBar");if(!h.check(bar&&bar.flickable===scroll&&scroll.height>0,"independent settings scroll"))return;scroll.contentY=Math.max(0,scroll.contentHeight-scroll.height);if(!h.check(back.visible&&back.mapToItem(h.get(m.panel),0,0).y===5,"fixed Back after scroll"))return;}
     if(h.sizeIndex===1){back.forceActiveFocus();if(!h.check(back.activeFocus&&pointer.keyClick(Qt.Key_Return,Qt.NoModifier,0),"actual keyboard X "+m.tool))return;h.phase=5;return;}
     const pos=back.mapToItem(window.contentItem,back.width/2,back.height/2);
     pointer.mouseMove(window.contentItem,pos.x,pos.y,0,Qt.NoButton,Qt.NoModifier);h.phase=6;return;
   }
   if(h.phase===6){const back=h.get(m.back);if(!h.check(back?.hovered&&back.fillColor===Colors.yellow&&back.contentGlowColor===Colors.red&&!back.destructive,"actual hovered canonical X "+m.tool))return;h.capture(h.get(m.panel),"compact-hover-"+m.tool);return;}
   if(h.phase===7){const back=h.get(m.back);if(!h.check(pointer.mousePress(back,back.width/2,back.height/2,Qt.LeftButton,Qt.NoModifier,0),"actual press "+m.tool))return;h.phase=8;return;}
   if(h.phase===8){const back=h.get(m.back);if(!h.check(back?.pressed&&back.fillColor===Colors.magenta&&back.foregroundColor===Colors.black&&!back.destructive,"actual pressed canonical X "+m.tool))return;h.capture(h.get(m.panel),"compact-pressed-"+m.tool);return;}
   if(h.phase===9){const back=h.get(m.back);if(!h.check(pointer.mouseRelease(back,back.width/2,back.height/2,Qt.LeftButton,Qt.NoModifier,0),"actual release "+m.tool))return;h.phase=5;return;}
   if(h.phase===5){if(!h.check(!h.get(m.panel)&&window.menuOpen&&h.docState()===h.snapshot,"back closes only menu without document changes "+m.tool))return;
     if(++h.index<h.menus.length){h.phase=2;return;}
     if(++h.sizeIndex<2){h.index=0;h.phase=1;return;}
     h.phase=10;return;}
   if(h.phase===10){h.snapshot=h.docState();if(h.click(h.get("soulRailTool_selection")))h.phase=11;return;}
   if(h.phase===11){const back=h.get("soulSelectionBack");if(!back)return;back.forceActiveFocus();if(!h.check(pointer.keyClick(Qt.Key_Escape,Qt.NoModifier,0),"actual Selection Escape without WK"))return;h.phase=12;return;}
   if(h.phase===12){if(!h.check(!h.get("soulSelectionPanel")&&window.menuOpen&&h.docState()===h.snapshot&&viewport.activeFocus,"Escape closes selection and restores canvas focus"))return;console.info("SOUL_MENU_FAMILY_NATIVE_PASS all six ordinary menus match, actual pointer + keyboard X, Escape canvas return, independent scroll, compact/wide");Qt.quit();}
  }
 }
}
