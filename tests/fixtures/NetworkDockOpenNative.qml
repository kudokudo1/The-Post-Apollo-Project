import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"
import "widgets/WidgetPositionPolicy.js" as Position
import "modules" as Modules
import "components"
ShellRoot {
 id:h
 property int step:0
 property int ticks:0
 property bool busy:false
 property real beforeCustom:0
 property real beforeLauncher:0
 TestEvent{id:pointer}
 QtObject{id:cpuOwner;property bool menuOpen:false;function toggle(){menuOpen=!menuOpen}}
 QtObject{id:source
    property var wifiObservedDevice:null;property var wifiObservedNetworks:[];property var wifiObservedActive:null;property bool wifiObservedEnabled:false;property real observedWifiLinkMbps:-1
    property var wiredObservedDevices:[];property bool ethernetSampleKnown:true;property string ethernetObservedName:"fixture-wire";property bool ethernetObservedConnected:true;property real ethernetObservedMbps:1000
    function requestConnectionManager(){throw Error("unexpected command");}
 }
 PanelWindow{
    id:top;screen:Quickshell.screens[0];anchors{top:true;left:true;right:true} margins{left:20;right:20}
    implicitHeight:70;exclusiveZone:70;WlrLayershell.layer:WlrLayer.Bottom;color:"#16051f"
    Row{
        id:row;anchors.right:parent.right;anchors.top:parent.top;anchors.topMargin:8;spacing:8
        Modules.Network{id:dock;networkWindow:window}
        Modules.Cpu{id:cpu;cpuPlusWindow:cpuOwner}
        Item{width:Math.min(380,top.width*.24);height:50}
    }
    NetworkSatelliteIcon{id:strong;stateName:"strong";overrideInk:window.menuOpen;foregroundOverride:dock.foregroundColor;x:20;y:20}
 }
 NetworkW{
    id:window;screen:top.screen;launcherOutput:top.screen;networkSource:source
    launcherFace:Qt.rect(top.margins.left+row.x+dock.x,top.margins.top+row.y+dock.y,dock.width,dock.height)
    dockTopReservation:top.exclusiveZone
 }
 function get(n,i=dock){if(i.objectName===n)return i;for(const child of i.children||[]){const q=get(n,child);if(q)return q;}return null;}
 function same(a,b){return String(a)===String(b);}
 function check(ok,msg){if(!ok){console.error("NETWORK_DOCK_OPEN_FAIL",h.step,msg);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i,button=Qt.LeftButton){return i&&pointer.mouseClick(i,i.width/2,i.height/2,button,Qt.NoModifier,0);}
 function actualOrigin(){return Qt.point(window.screen.width-window.width-window.margins.right,window.margins.top);}
 function expected(){return Position.topDockOrigin(window.placementOwner.usableArea,window.placementOwner.footprint,window.launcherFace,true);}
 function paintOpen(){return [get("networkSelectedLinkName"),get("networkSelectedLinkSignal"),get("networkSelectedLinkSpeed"),get("networkReadoutOpen"),get("networkReadoutClose")].every(i=>same(i.color,dock.openForegroundColor))&&same(dock.foregroundColor,cpu.foregroundColor)&&same(dock.contentGlowColor,cpu.contentGlowColor)&&same(dock.sampledGlowColor,dock.openGlowColor);}
 function capture(item,name,next){busy=true;item.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;busy=false;step=next;});}
 Timer{interval:300;repeat:true;running:true;onTriggered:{
    if(h.busy)return;if(++h.ticks>70){h.check(false,"timeout");return;}
    const read=h.get("networkLinkReadout"),wave=h.get("networkEthernetWave"),sat=h.get("networkDockSatellite");
    if(!read||!wave||!sat||dock.width<20||!top.screen)return;
    if(h.step===0){if(!h.check(!dock.open&&!sat.overrideInk&&same(sat.satelliteInk,Colors.cyan)&&same(h.get("networkSelectedLinkName").color,Colors.white)&&same(strong.satelliteInk,Colors.cyan),"closed semantic Wi-Fi and strong satellite"))return;h.capture(row,"network-closed-dock",1);return;}
    if(h.step===1){if(!h.check(h.click(dock)&&window.menuOpen&&window.selectedMode==="wifi","actual dock Wi-Fi open"))return;cpuOwner.menuOpen=true;h.step++;return;}
    if(h.step===2){const p=h.expected(),a=h.actualOrigin();if(!h.check(h.paintOpen()&&sat.overrideInk&&same(sat.satelliteInk,Colors.magenta)&&same(h.get("networkOfflineStar").color,Colors.magenta)&&same(strong.satelliteInk,Colors.magenta),"all Wi-Fi artwork/readout/glow follows adjacent CPU open"))return;if(!h.check(p.ok&&a.x===p.x&&a.y===0&&window.respectedTopReservation===70&&window.placementOwner.usableArea.height===window.screen.height-70,"actual default near own dock, not duplicated bar offset "+JSON.stringify(a)))return;console.info("NETWORK_ANCHOR_RECEIPT",a.x,a.y,window.launcherFace.x,window.launcherFace.width,window.width,window.height);h.capture(row,"network-open-dock",3);return;}
    if(h.step===3){const frame=h.get("networkWindowFrame",window.contentItem);h.capture(frame,"network-near-owner-frame",4);return;}
    if(h.step===4){if(!h.check(h.click(h.get("managedHeaderClose",window.contentItem))&&!dock.open,"actual header clears open state"))return;cpuOwner.menuOpen=false;read.ethernetName="fixture-wire";read.ethernetConnected=true;read.ethernetSpeed="1000";h.click(dock,Qt.RightButton);h.step++;return;}
    if(h.step===5){if(!h.check(!dock.open&&wave.visible&&same(wave.ink,Colors.white)&&same(h.get("networkEthernetPulse").color,Colors.cyan)&&same(h.get("networkSelectedLinkName").color,Colors.cyan),"closed wired colors unchanged"))return;h.capture(row,"network-ethernet-closed",6);return;}
    if(h.step===6){if(!h.check(h.click(dock)&&window.menuOpen&&window.selectedMode==="ethernet","right-click selected wired remains actual mode"))return;cpuOwner.menuOpen=true;h.step++;return;}
    if(h.step===7){if(!h.check(h.paintOpen()&&same(wave.ink,Colors.magenta)&&same(h.get("networkEthernetPulse").color,Colors.magenta),"wired waveform/pulse/readout all selected"))return;console.info("NETWORK_WIRED_WIDTH",dock.width);h.capture(row,"network-ethernet-open",8);return;}
    if(h.step===8){const p=window.placementOwner,a=h.actualOrigin();if(!h.check(p.request(window.screen.name,Math.max(0,a.x-40),32),"existing custom position accepted"))return;h.step++;return;}
    if(h.step===9){const p=window.placementOwner;h.beforeCustom=p.left;h.beforeLauncher=window.launcherFace.x;row.spacing=20;h.step=91;return;}
    if(h.step===91){const p=window.placementOwner;if(window.launcherFace.x===h.beforeLauncher)return; // layout must deliver the new actual launcher face before reset
       if(!h.check(p.custom&&p.left===h.beforeCustom&&p.top===Math.min(32,p.usableArea.height-p.footprint.height),"custom stays independent of moving dock"))return;if(!h.check(p.reset(),"explicit reset from settled current launcher"))return;h.step=10;return;}
    if(h.step===10){const p=h.expected(),a=h.actualOrigin();if(!h.check(!window.placementOwner.custom&&a.x===p.x&&a.y===0,"reset follows current actual dock "+JSON.stringify(a)))return;console.info("NETWORK_DOCK_OPEN_NATIVE_PASS");Qt.quit();}
 }}
}
