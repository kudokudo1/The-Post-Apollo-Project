import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"
import "modules" as Modules
import "components"
ShellRoot{
 id:h
 property int step:0
 property int ticks:0
 property bool busy:false
 TestEvent{id:pointer}
 QtObject{id:cpuOwner;property bool menuOpen:false;function toggle(){menuOpen=!menuOpen}}
 QtObject{id:source
    property var wifiObservedDevice:null;property var wifiObservedNetworks:[];property var wifiObservedActive:null;property bool wifiObservedEnabled:false;property real observedWifiLinkMbps:-1
    property var wiredObservedDevices:[];property bool ethernetSampleKnown:true;property string ethernetObservedName:"fixture-wire";property bool ethernetObservedConnected:true;property real ethernetObservedMbps:1000
 }
 PanelWindow{id:top;screen:Quickshell.screens[0];anchors{top:true;left:true;right:true}
    implicitHeight:80;exclusiveZone:80;WlrLayershell.layer:WlrLayer.Bottom;color:"#16051f"
    Item{id:stage;x:20;y:0;width:row.width+48;height:80
       Row{id:row;x:20;y:15;spacing:12
          Modules.Network{id:dock;networkWindow:window}
          Modules.Cpu{id:cpu;cpuPlusWindow:cpuOwner}
       }
    }
 }
 NetworkW{id:window;screen:top.screen;launcherOutput:top.screen;networkSource:source;launcherFace:Qt.rect(stage.x+row.x+dock.x,row.y,dock.width,dock.height);dockTopReservation:top.exclusiveZone}
 function get(n,i=dock){if(i.objectName===n)return i;for(const c of i.children||[]){const q=get(n,c);if(q)return q;}return null;}
 function check(ok,label){if(!ok){console.error("NETWORK_GLOW_FAIL",step,label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function same(a,b){return String(a)===String(b);}
 function move(i,x,y){return pointer.mouseMove(i,x,y,30,Qt.NoButton,Qt.NoModifier);}
 function click(i){return pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function capture(name,next){busy=true;stage.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;busy=false;step=next;});}
 Timer{interval:300;repeat:true;running:true;onTriggered:{
   if(h.busy)return;if(++h.ticks>90){h.check(false,"timeout");return;}
   const read=h.get("networkLinkReadout"),shadow=h.get("buttonSampledArtworkGlow");
   if(!read||!shadow||dock.width<20)return;
   if(h.step===0){h.move(stage,stage.width-2,stage.height-2);if(!h.check(!dock.open&&!dock.hovered&&dock.contentGlowOpacity===cpu.contentGlowOpacity,"idle canonical intensity"))return;
      console.info("NETWORK_GLOW_GEOMETRY",JSON.stringify({x:row.x,y:row.y,w:dock.width,h:dock.height,cx:row.x+cpu.x,cw:cpu.width,rx:row.x+read.x,ry:row.y+read.y,rw:read.width,rh:read.height,gpu:dock.sourceLocalGlowAvailable}));
      h.capture("idle",1);return;}
   if(h.step===1){h.move(dock,dock.width/2,dock.height/2);h.step++;return;}
   if(h.step===2){if(!h.check(dock.sourceLocalGlowAvailable&&dock.hovered&&!dock.open&&dock.contentGlowOpacity>dock.contentGlowIdleOpacity&&dock.contentGlowOpacity===cpu.contentGlowHoverOpacity&&shadow.requestedVisible&&shadow.sourceAttached&&shadow.safeSource===read&&!dock.idleLocalGlow,"actual shared hover intensity and exact source"))return;h.capture("hover",21);return;}
   if(h.step===21){shadow.requestedVisible=false;h.capture("hover-no-artwork-glow",22);return;}
   if(h.step===22){shadow.requestedVisible=Qt.binding(()=>dock.contentGlowEnabled);h.step=3;return;}
   if(h.step===3){if(!h.check(h.click(dock)&&window.menuOpen,"actual open owner"))return;cpuOwner.menuOpen=true;h.move(stage,stage.width-2,stage.height-2);h.step++;return;}
   if(h.step===4){if(!h.check(dock.open&&!dock.hovered&&dock.contentGlowOpacity===cpu.contentGlowOpacity&&same(dock.contentGlowColor,Colors.magenta)&&shadow.requestedVisible&&shadow.sourceAttached&&shadow.safeSource===read&&!dock.idleLocalGlow&&shadow.width===read.width&&shadow.height===read.height,"actual open halo stays attached after pointer left"))return;
      console.info("NETWORK_GLOW_EFFECT",shadow.requestedVisible,shadow.sourceAttached,shadow.opacity,shadow.width,shadow.height);
      h.capture("open",41);return;}
   if(h.step===41){shadow.requestedVisible=false;h.capture("open-no-artwork-glow",42);return;}
   if(h.step===42){shadow.requestedVisible=Qt.binding(()=>dock.contentGlowEnabled);h.step=5;return;}
   if(h.step===5){if(!h.check(window.menuOpen&&h.click(h.get("managedHeaderClose",window.contentItem))&&!dock.open,"native close clears glow state"))return;cpuOwner.menuOpen=false;h.move(stage,stage.width-2,stage.height-2);h.step++;return;}
   if(h.step===6){if(!h.check(!dock.open&&!dock.hovered&&dock.idleLocalGlow&&!shadow.requestedVisible,"closed after actual header close"))return;h.capture("closed-again",7);return;}
   if(h.step===7){console.info("NETWORK_GLOW_NATIVE_PASS");Qt.quit();}
 }}
}
