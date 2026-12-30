import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "modules"
import "widgets"
ShellRoot{
 id:h
 property int step:0
 property int tries:0
 property bool busy:false
 TestEvent{id:pointer}
 PanelWindow{screen:Quickshell.screens[0];anchors{bottom:true;right:true}
 implicitWidth:70;implicitHeight:70;color:"transparent"
 SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}}
 SoulW{id:window;screen:Quickshell.screens[0]}
 function find(i,name){if(!i)return null;if(i.objectName===name)return i;for(const c of i.children||[]){const p=find(c,name);if(p)return p;}return null;}
 function get(name){return find(window.contentItem,name);}
 function check(ok,label){if(!ok){console.error("SOUL_APOLLO_ENGINE_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function grab(name){h.busy=true;h.get("soulWidgetFrame").grabToImage(img=>{img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png");h.busy=false;h.step++;});}
 Timer{interval:300;repeat:true;running:true;onTriggered:{
   if(h.busy)return;if(++h.tries>100){h.check(false,"timeout "+h.step);return;}
   if(h.step===0){if(dock.buttonItem.alternateArtworkReady&&h.click(dock.buttonItem))h.step++;return;}
   const rail=h.get("soulRail_upper-1"),key=h.get("soulRailTool_artboard"),title=h.get("soulHeading"),frame=h.get("soulWidgetFrame");
   if(!rail||!key||!title||!frame)return;
   if(h.step===1){if(!h.check(title.text==="Inferno’s Soul // Apollo Engine"&&title.x===6&&title.contentWidth<=title.width&&dock.buttonItem.entryAccessibleName===title.text,"public exact engine title and unchanged artwork launcher"))return;h.grab(Quickshell.env("SOUL_GLOW_CASE")+"-default");return;}
   if(h.step===2){if(!h.check(h.click(h.get("soulRailTool_help")),"actual Help opens"))return;h.step++;return;}
   if(h.step===3){if(!h.check(h.get("soulHelpHeading")?.text==="Inferno’s Soul // Apollo Engine // HELP","actual Help exact instrument title"))return;h.grab(Quickshell.env("SOUL_GLOW_CASE")+"-selected");return;}
   if(h.step===4){if(!h.check(h.click(h.get("soulHelpBack")),"close active canvas controls"))return;window.layoutDraft.setExtent("right-inner",160);window.layoutDraft.setExtent("upper-1",42);window.requestSizeTick(100);h.step++;return;}
   if(h.step===5){if(frame.width<1500)return;h.grab(Quickshell.env("SOUL_GLOW_CASE")+"-full");return;}
   if(h.step===6){window.requestSizeTick(0);h.step++;return;}
   if(h.step===7){if(frame.width>1100)return;if(!h.check(title.text==="Inferno’s Soul // Apollo Engine"&&title.contentWidth<=title.width,"compact title preserved and fits"))return;h.grab(Quickshell.env("SOUL_GLOW_CASE")+"-compact");return;}
   if(h.step===8){console.warn("SOUL_APOLLO_ENGINE_PASS");Qt.quit();}
 }}
}
