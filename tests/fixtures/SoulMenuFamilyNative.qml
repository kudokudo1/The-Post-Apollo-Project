import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "modules"
import "widgets"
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
   if(h.phase===2){h.snapshot=h.docState();if(h.click(h.get("soulRailTool_"+m.tool)))h.phase=3;return;}
   if(h.phase===3){const panel=h.get(m.panel),back=h.get(m.back);if(!panel||!back)return;
     const frame=h.find(panel,"soulMenuFrame"),body=h.find(panel,"soulMenuBody"),at=panel.mapToItem(area,0,0),b=back.mapToItem(panel,0,0);
     const size=[panel.width,panel.height];
     if(h.index===0)h.ordinarySize=size;
     if(!h.check(frame&&body&&back.bordered&&back.borderThickness===1&&back.idleBorderGlowEnabled&&back.labelText==="BACK"
       &&back.width===45&&back.height===24&&b.x>=0&&b.y>=0&&b.x+back.width<=panel.width&&b.y+back.height<body.y
       &&at.x===4&&at.y===4&&size[0]===h.ordinarySize[0]&&size[1]===h.ordinarySize[1]
       &&panel.width<=area.width-8&&panel.height<=area.height-8&&viewport.visible
       &&h.get("soulWorkspaceVerticalBar").flickable===viewport,"ordinary frame/back/gutter "+m.tool+" "+JSON.stringify({size,at,body:[body?.x,body?.y,body?.width,body?.height],area:[area.width,area.height]})))return;
     if(!h.check(h.docState()===h.snapshot,"menu opening preserves artwork/camera "+m.tool))return;
     h.capture(panel,(h.sizeIndex===0?"compact-":"wide-")+m.tool);return;}
   if(h.phase===4){
     const back=h.get(m.back);
     if(!back)return;
     if(m.tool==="settings"){const scroll=h.get("soulLayoutEditorViewport"),bar=h.get("soulSettingsInternalBar");if(!h.check(bar&&bar.flickable===scroll&&scroll.height>0,"independent settings scroll"))return;scroll.contentY=Math.max(0,scroll.contentHeight-scroll.height);if(!h.check(back.visible&&back.mapToItem(h.get(m.panel),0,0).y===5,"fixed Back after scroll"))return;}
     if(h.sizeIndex===1){back.forceActiveFocus();if(!h.check(back.activeFocus&&pointer.keyClick(Qt.Key_Return,Qt.NoModifier,0),"actual keyboard Back "+m.tool))return;}
     else if(!h.check(h.click(back),"actual pointer Back "+m.tool))return;
     h.phase=5;return;
   }
   if(h.phase===5){if(!h.check(!h.get(m.panel)&&window.menuOpen&&h.docState()===h.snapshot,"back closes only menu without document changes "+m.tool))return;
     if(++h.index<h.menus.length){h.phase=2;return;}
     if(++h.sizeIndex<2){h.index=0;h.phase=1;return;}
     console.info("SOUL_MENU_FAMILY_NATIVE_PASS all six ordinary menus match, actual pointer + keyboard Back, independent scroll, compact/wide");Qt.quit();}
  }
 }
}
