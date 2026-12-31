import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "modules" as Modules
import "components"
ShellRoot{
 id:h
 property int step:0
 property int ticks:0
 property bool busy:false
 property real beforeRight:0
 TestEvent{id:pointer}
 QtObject{id:audio;property bool muted:true;property real volume:.6}
 QtObject{id:sink;property bool ready:true;property var audio:hAudio}
 readonly property var hAudio:audio
 PanelWindow{id:top;screen:Quickshell.screens[0];anchors{top:true;left:true;right:true} margins{left:20;right:20}
    implicitHeight:70;exclusiveZone:70;WlrLayershell.layer:WlrLayer.Bottom;color:Colors.black
    Modules.Volumebar{id:dock;x:Math.round(top.width*.5);y:8;mixerOutput:top.screen;mixerLauncherOutput:top.screen;mixerLauncherFace:Qt.rect(top.margins.left+x,top.margins.top+y,width,height);mixerDockTopReservation:top.exclusiveZone}
 }
 function get(n,i=dock){if(i.objectName===n)return i;for(const c of i.children||[]){const q=get(n,c);if(q)return q;}return null;}
 function perimeter(i){if(i.objectName==="apolloMixerResizePerimeter"&&i.index===2)return i;for(const c of i.children||[]){const q=perimeter(c);if(q)return q;}return null;}
 function check(ok,label){if(!ok){console.error("VOLUME_DOCK_FAMILY_FAIL",step,label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function same(a,b){return String(a)===String(b);}
 function click(i,button=Qt.LeftButton){return i&&pointer.mouseClick(i,i.width/2,i.height/2,button,Qt.NoModifier,0);}
 function actual(w){return w.screen.width-w.width-w.margins.right;}
 function capture(name,next){busy=true;dock.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;busy=false;step=next;});}
 Timer{interval:300;repeat:true;running:true;onTriggered:{
    if(h.busy)return;if(++h.ticks>120){h.check(false,"timeout");return;}
    const face=h.get("volume-dock-face"),text=h.get("volume-dock-readout"),read=h.get("volumeDockObservedReadout"),m=dock.mixerWindow;
    if(!face||!text||!read||dock.width<20)return;
    if(h.step===0){read.sink=null;if(!h.check(!dock.open&&same(face.color,Colors.blue)&&face.text.includes(String(Colors.white)),"closed unavailable canonical"))return;h.capture("volume-unavailable-closed",1);return;}
    if(h.step===1){if(!h.check(h.click(dock),"actual Volume opens mixer"))return;h.step++;return;}
    if(h.step===2){if(!m?.menuOpen||m.restorePending||m.width!==m.implicitWidth)return;const p=m.placementOwner;
       if(!h.check(dock.open&&same(face.color,Colors.magenta)&&same(text.color,Colors.magenta)&&!face.text.includes(String(Colors.white))&&same(dock.contentGlowColor,Colors.magenta)&&p.dockDefault?.ok&&h.actual(m)===p.dockDefault.x&&m.margins.top===0,"unavailable open canonical and actual default "+h.actual(m)+" "+JSON.stringify(p.dockDefault)))return;
       h.capture("volume-unavailable-open",3);return;}
    if(h.step===3){if(!h.check(h.click(dock)&&!m.menuOpen,"actual close"))return;read.sink=sink;h.step++;return;}
    if(h.step===4){if(!h.check(read.muted&&same(face.color,Colors.yellow)&&face.text.includes(String(Colors.white))&&same(text.color,Colors.white),"closed mute semantics unchanged"))return;h.capture("volume-muted-closed",5);return;}
    if(h.step===5){if(!h.check(h.click(dock)&&m.menuOpen,"real muted click"))return;h.step++;return;}
    if(h.step===6){if(!h.check(same(face.color,Colors.magenta)&&same(text.color,Colors.magenta)&&!face.text.includes(String(Colors.white))&&same(dock.contentGlowColor,Colors.magenta),"open mute all actual artwork selected"))return;h.capture("volume-muted-open",7);return;}
    if(h.step===7){if(!h.check(h.click(dock,Qt.RightButton)&&!audio.muted&&m.menuOpen,"native right-click preserved mock mute owner only"))return;if(!h.check(m.sizeTick===33||m.requestSizeTick(33),"preset resizing actual"))return;h.step++;return;}
    if(h.step===8){if(m.width!==m.implicitWidth)return;if(!h.check(m.placementOwner.dockDefault?.ok&&!m.placementOwner.custom&&h.actual(m)===m.placementOwner.dockDefault.x,"preset stays default dock centered"))return;h.beforeRight=m.margins.right;
       if(!h.check(m.handleResizeKey(Qt.Key_QuoteLeft,Qt.NoModifier,true,false),"actual perimeter arm"))return;const edge=h.perimeter(m.contentItem),x=edge.width/2,y=edge.height/2;
       pointer.mousePress(edge,x,y,Qt.LeftButton,Qt.NoModifier,20);pointer.mouseMove(edge,x-90,y,20,Qt.LeftButton,Qt.NoModifier);
       if(!h.check(m.sizeTick>33&&m.margins.right===h.beforeRight,"held physical right edge"))return;pointer.mouseRelease(edge,x-90,y,Qt.LeftButton,Qt.NoModifier,20);m.handleResizeKey(Qt.Key_QuoteLeft,Qt.NoModifier,false,false);h.step++;return;}
    if(h.step===9){if(m.width!==m.implicitWidth)return;if(!h.check(m.placementOwner.custom&&m.margins.right===h.beforeRight&&m.placementOwner.left===h.actual(m),"explicit perimeter commit retains right edge as session pose"))return;
       if(!h.check(m.placementOwner.reset(),"reset re-centers"))return;h.step++;return;}
    if(h.step===10){if(!h.check(!m.placementOwner.custom&&h.actual(m)===m.placementOwner.dockDefault.x,"default re-centers actual mixer"))return;console.info("VOLUME_DOCK_FAMILY_NATIVE_PASS");Qt.quit();}
 }}
}
