import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "modules"
import "widgets"
import "services/tesseract" as Spatial
ShellRoot{
 id:h
 property int phase:0
 property int ticks:0
 property int attempts:0
 TestEvent{id:pointer}
 TestCase{id:mouse;when:false}
 Spatial.SpatialWidgetRegistry{id:registry}
 PanelWindow{
  screen:Quickshell.screens[0];anchors{bottom:true;right:true}
  implicitWidth:70;implicitHeight:70;color:"transparent"
  SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}
 }
 SoulW{id:window;screen:Quickshell.screens[0]
  Spatial.SpatialWidgetRegistration{registry:registry;owner:window;widgetId:"soul";displayName:"SOUL"}
 }
 function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const m=find(c,name);if(m)return m;}return null;}
 function require(ok,label){if(!ok){console.error("SOUL_SIZE_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function dragTo(slider,goal){
    const thumb=find(slider,"selectorHardwareThumb");
    if(!require(thumb&&thumb.width&&slider.handleTravel()>0,"actual size thumb"))return;
    const p=thumb.mapToItem(slider,thumb.width/2,thumb.height/2),dest=p.y+slider.handleYForValue(goal)-slider.handleYForValue(slider.currentValue);
    mouse.mousePress(slider,p.x,p.y);mouse.mouseMove(slider,p.x,dest,20,Qt.LeftButton);mouse.mouseRelease(slider,p.x,dest);
 }
 Timer{
  interval:350;repeat:true;running:true
  onTriggered:{
   if(++h.ticks>80){h.require(false,"timeout "+h.phase);return;}
   if(!dock.buttonItem.alternateArtworkReady)return;
   if(h.phase===0){if(pointer.mouseClick(dock.buttonItem,25,25,Qt.LeftButton,Qt.NoModifier,0))h.phase++;return;}
   if(h.phase===10){if(h.require(!window.menuOpen&&window.sizeTick===0&&!window.requestSizeTick(33),"closed owner refuses requests")){window.toggle();h.phase++;}return;}
   const frame=h.find(window.contentItem,"soulWidgetFrame"),chrome=h.find(frame,"managedWidgetChrome"),cube=h.find(chrome,"managedHeaderCube");
   if(!cube||!cube.visible||!cube.width)return;
   const slider=h.find(chrome,"tesseractSizeSlider");
   if(h.phase===1){
      if(!h.require(window.sizeTick===33&&window.panelWidth===1120&&window.panelHeight===790&&frame.width===1120&&frame.height===790&&registry.ownerFor("soul")===window&&registry.ownerFor("git")===null,"actual standard Soul geometry and exact independent registry"))return;
      if(h.require(pointer.mouseClick(cube,cube.width/2,cube.height/2,Qt.MiddleButton,Qt.NoModifier,0),"actual Tesseract open"))h.phase++;return;}
   if(h.phase===2){if(!h.require(frame.managedManagementOpen&&slider&&slider.enabledSlider&&slider.maximumValue===100&&frame.tesseractResizeStops.length===4,"actual four-stop shared Tesseract slider"))return;h.dragTo(slider,48);h.phase++;return;}
   if(h.phase===3){
      if(window.sizeTick===33&&++h.attempts<4){h.phase=2;return;}
      const f=(window.sizeTick-33)/34,w=Math.round(1120+(Math.min(1360,window.normalWidthBudget)-1120)*f),ht=Math.round(790+(Math.min(920,window.normalHeightBudget)-790)*f);
      if(!h.require(window.sizeTick>=46&&window.sizeTick<=50&&window.panelWidth===w&&window.panelHeight===ht&&window.rightOffset===247,"native continuous Soul geometry "+[window.sizeTick,window.panelWidth,window.panelHeight]))return;
      chrome.stepSize(1);h.phase++;return;}
   if(h.phase===4){if(!h.require(window.sizeTick===67&&window.panelWidth===Math.min(1360,window.normalWidthBudget)&&window.panelHeight===Math.min(920,window.normalHeightBudget),"exact large screen-clamped family"))return;if(slider)slider.valueRequested(99);h.phase++;return;}
   if(h.phase===5){if(!h.require(window.sizeTick===99&&!window.fullscreen&&window.rightOffset===247&&window.panelWidth<=window.normalWidthBudget&&window.panelHeight<=window.normalHeightBudget,"99 never releases clearance"))return;chrome.stepSize(1);h.phase++;return;}
   if(h.phase===6){if(!h.require(window.sizeTick===100&&window.fullscreen&&window.rightOffset===0&&window.bottomOffset===0&&window.width===1920&&window.height===1080&&!window.requestSizeTick(101),"native full releases reserves exactly"))return;chrome.stepSize(-1);h.phase++;return;}
   if(h.phase===7){if(!h.require(window.sizeTick===67&&!window.fullscreen&&window.rightOffset===247&&window.bottomOffset===80,"restore normal reserves"))return;chrome.stepSize(-1);h.phase++;return;}
   if(h.phase===8){if(!h.require(window.sizeTick===33&&window.panelWidth===1120&&window.panelHeight===790,"return standard"))return;chrome.stepSize(-1);h.phase++;return;}
   if(h.phase===9){if(!h.require(window.sizeTick===0&&window.panelWidth===1000&&window.panelHeight===720,"exact compact"))return;window.requestClose();h.phase++;return;}
   if(h.phase===10){if(h.require(!window.menuOpen&&window.sizeTick===0&&!window.requestSizeTick(33),"closed owner refuses requests")){window.toggle();h.phase++;}return;}
   if(h.phase===11){if(!h.require(window.menuOpen&&window.sizeTick===0&&registry.ownerFor("soul")===window,"session-local size retained"))return;console.info("SOUL_SIZE_NATIVE_PASS git_stops=4 default=1120x790 drag=1 full=1 clamp=1 registry=1 lifetime=1");Qt.quit();}
  }
 }
}
