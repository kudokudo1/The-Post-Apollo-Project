import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "modules"
import "widgets"
import "components"
ShellRoot {
 id:h
 property int step:0
 property int ticks:0
 property bool waiting:false
 property bool musicOpen:false
 TestEvent{id:pointer}
 PanelWindow {
  id:dockHost
  screen:Quickshell.screens[0]
  anchors{bottom:true;right:true}
  margins{bottom:10;right:180}
  implicitWidth:150;implicitHeight:70;exclusiveZone:0
  color:"transparent";surfaceFormat.opaque:false
  WlrLayershell.layer:WlrLayer.Top
  MusicCreationStationDock{id:music;anchors.right:parent.right;menuOpen:h.musicOpen;onToggleRequested:h.musicOpen=!h.musicOpen}
  SoulDock{id:soul;anchors.right:music.left;anchors.rightMargin:-12;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}
 }
 SoulW{id:window;screen:Quickshell.screens[0];frameColor:soul.frameColor;reservedRight:247}
 function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const m=find(c,name);if(m)return m;}return null;}
 function require(ok,label){if(!ok){console.error("SOUL_DOCK_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(item){return item&&pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function capture(item,name){h.waiting=true;item.grabToImage(img=>{if(!h.require(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;h.waiting=false;h.step++;});}
 function flame(item){return item?.flameMode&&item.palette.length===5&&Qt.colorEqual(item.palette[0],Colors.white)&&Qt.colorEqual(item.palette[1],Colors.yellow)&&Qt.colorEqual(item.palette[2],Colors.orange)&&Qt.colorEqual(item.palette[3],Colors.magenta)&&Qt.colorEqual(item.palette[4],Colors.rose);}
 Timer {
  interval:220;repeat:true;running:true
  onTriggered:{
   if(++h.ticks>100){h.require(false,"timeout "+h.step);return;}
   if(h.waiting||!soul.buttonItem.alternateArtworkReady||!music.buttonItem.alternateArtworkReady)return;
   const frame=h.find(window.contentItem,"soulWidgetFrame");
   if(h.step===0){
    if(!h.require(!window.menuOpen&&!frame.visible&&!h.musicOpen&&music.x-soul.x===58&&soul.buttonItem.width===50&&soul.buttonItem.alternateArtworkSource.toString().endsWith("/assets/prism/soul-kudo.svg"),"actual static Soul art and separate adjacent dock"))return;
    if(!h.require(h.flame(h.find(soul,"soulDockFlameFront"))&&h.flame(h.find(soul,"soulDockFlameRear"))&&!h.find(music,"musicCreationStationDockSpectralFront").flameMode,"flame palette opt-in and Music unchanged"))return;
    h.capture(soul,"soul-dock");return;
   }
   if(h.step===1){if(h.require(h.click(soul.buttonItem),"actual Soul dock pointer"))h.step++;return;}
   if(h.step===2){
    if(!h.require(window.menuOpen&&frame.visible&&!h.musicOpen&&soul.buttonItem.selected&&frame.widgetName==="SOUL","independent opened Soul with standard header"))return;
    const d=window.layoutDraft,pencil=h.find(frame,"soulPaneOneSection_2_button_2");
    if(!h.require(d.paneOneActiveButton==="1:1"&&pencil?.selected&&d.setStroke("1:1","thickness",12)&&d.setStroke("1:1","opacity",77)&&d.setStroke("1:0","thickness",25)&&d.setStroke("1:0","opacity",91),"cold actual Pencil default and independent tool settings"))return;
    const front=h.find(frame,"projectorFamilyInnerGlow"),rear=h.find(frame,"projectorFamilyOuterGlow"),divider=h.find(frame,"projectorFamilyDividerGlow"),title=h.find(frame,"soulHeadingFlame");
    if(!h.require(h.flame(front)&&h.flame(rear)&&h.flame(divider)&&h.flame(title)&&h.find(frame,"managedHeaderClose")&&!h.find(frame,"soulBackButton")&&!h.find(frame,"soulRailTool_back")&&h.find(frame,"soulRail_upper-2").visible&&h.find(frame,"soulSnapRail")&&!frame.managedHeaderExtras,"actual flame header and standalone Close without redundant Back; secondary instrument visible"))return;
    h.capture(frame,"soul-window");return;
   }
   if(h.step===3){if(!h.require(window.layoutDraft.togglePaneButton(1,0)&&window.layoutDraft.paneOneActiveButton==="1:0","switch real tool while open"))return;const manager=h.find(frame,"soulRailTool_artboard"),picture=h.find(manager,"soulCanvasManagerPictureIcon");
    if(!h.require(manager?.customArtwork&&manager.labelText===""&&picture?.visible&&manager.customPrimaryGlowSource===picture&&h.click(manager),"actual framed Canvas manager icon and pointer"))return;h.step=31;return;}
   if(h.step===31){if(!h.require(window.artboardOpen&&h.click(h.find(frame,"soulArtboardControlsClose")),"actual Canvas manager still opens and context closes"))return;h.step=32;return;}
   if(h.step===32){if(h.require(window.menuOpen&&!window.artboardOpen&&window.layoutDraft.paneOneActiveButton==="1:0"&&h.click(h.find(frame,"soulRailTool_help")),"actual contextual Help pointer"))h.step=4;return;}
   if(h.step===4){if(!h.require(window.menuOpen&&window.helpOpen&&h.click(h.find(frame,"soulHelpBack")),"actual contextual Help Back remains"))return;h.step++;return;}
   if(h.step===5){if(!h.require(window.menuOpen&&!window.helpOpen&&window.layoutDraft.paneOneActiveButton==="1:0"&&h.click(h.find(frame,"managedHeaderClose")),"Help Back retains Soul; actual standard close"))return;h.step++;return;}
   if(h.step===6){if(!h.require(!window.menuOpen&&!h.musicOpen&&h.click(music.buttonItem),"Music separate"))return;h.step++;return;}
   if(h.step===7){if(!h.require(h.musicOpen&&!window.menuOpen&&h.click(soul.buttonItem),"Soul independent of Music"))return;h.step++;return;}
   if(h.step===8){const d=window.layoutDraft,pencil=h.find(frame,"soulPaneOneSection_2_button_2");if(!h.require(window.menuOpen&&h.musicOpen&&d.paneOneActiveButton==="1:1"&&pencil?.selected&&d.activeStroke.thickness===12&&d.activeStroke.opacity===77&&d.strokeFor("1:0").thickness===25&&d.strokeFor("1:0").opacity===91,"reopen selects Pencil, retains both tool settings"))return;if(!h.require(h.click(soul.buttonItem),"dock toggle while Music remains open"))return;h.step++;return;}
   if(h.step===9){if(!h.require(!window.menuOpen&&h.musicOpen,"both owners independent"))return;console.info("SOUL_DOCK_NATIVE_PASS static_art=1 adjacency=58 flame_dock=1 flame_frame=1 flame_header=1 header_back_absent=1 rail_back_absent=1 help_back=1 close=1 independence=1");Qt.quit();}
  }
 }
}
