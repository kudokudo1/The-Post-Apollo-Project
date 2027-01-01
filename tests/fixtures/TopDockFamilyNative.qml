import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"
import "widgets/weather"
import "modules" as Modules
import "components"
ShellRoot {
 id:h
 property int stage:0
 property int index:0
 property int ticks:0
 property real frozenX:0
 property bool busy:false
 readonly property var windows:[cpu,weather,time]
 readonly property var launchers:[cpuDock,weatherDock,clockDock]
 TestEvent{id:pointer}
 PanelWindow{
    id:top;screen:Quickshell.screens[0];anchors{top:true;left:true;right:true} margins{left:20;right:20}
    implicitHeight:70;exclusiveZone:70;WlrLayershell.layer:WlrLayer.Bottom;color:Colors.black
    Row{id:row;x:Math.round(top.width*.32);y:8;spacing:38
      Modules.Cpu{id:cpuDock;cpuPlusWindow:cpu}
      Modules.Weather{id:weatherDock;weatherStationWindow:weather;weatherService:null}
      Item{width:120;height:50}
      Modules.Clock{id:clockDock;timeWindow:time}
    }
 }
 CpuPlusW{id:cpu;screen:top.screen;systemTelemetry:null;fanControl:null;launcherOutput:top.screen;launcherFace:h.face(cpuDock);dockTopReservation:top.exclusiveZone;rcaTopReservation:top.exclusiveZone}
 WeatherStationW{id:weather;screen:top.screen;keyboardActive:false;launcherOutput:top.screen;launcherFace:h.face(weatherDock);usbCPatchTopReservation:top.exclusiveZone}
 TimeW{id:time;screen:top.screen;keyboardActive:false;launcherOutput:top.screen;launcherFace:h.face(clockDock);dockClock:clockDock;usbCPatchTopReservation:top.exclusiveZone}
 function face(i){return Qt.rect(top.margins.left+row.x+i.x,top.margins.top+row.y+i.y,i.width,i.height);}
 function actual(w){return Qt.point(w.screen.width-w.width-w.margins.right,w.margins.top+(w===cpu?w.instrumentTopReservation:0));}
 function expected(w,f){const a=w.placementOwner.usableArea,foot=w.placementOwner.footprint;return Math.max(a.x,Math.min(a.x+a.width-foot.width,Math.round(f.x+f.width/2-foot.width/2)));}
 function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null;}
 function button(i){if(typeof i.open==="boolean"&&i.foregroundColor!==undefined)return i;for(const c of i.children||[]){const q=button(c);if(q)return q;}return null;}
 function check(ok,label){if(!ok){console.error("TOP_DOCK_FAMILY_FAIL",h.index,h.stage,label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function capture(i,name,next){busy=true;i.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;busy=false;stage=next;});}
 Timer{interval:300;repeat:true;running:true;onTriggered:{
    if(h.busy)return;if(++h.ticks>130){h.check(false,"timeout");return;}
    const w=h.windows[h.index],launcher=h.launchers[h.index],b=h.button(launcher),p=w.placementOwner;if(!b||!p.ready||!w.screen)return;
    if(h.stage===0){if(!h.check(!w.menuOpen&&h.click(b)&&w.menuOpen,"real launcher opens owner"))return;h.stage++;return;}
    if(h.stage===1){if(w.width<=0||!p.capturedLauncher||Math.abs(w.width-w.implicitWidth)>1)return;const a=h.actual(w),x=h.expected(w,p.capturedLauncher.face);
       if(!h.check(p.dockDefault?.ok&&a.x===x&&p.left===x&&a.y===p.defaultOrigin.y&&!p.custom&&String(b.foregroundColor)===String(Colors.magenta)&&String(b.contentGlowColor)===String(Colors.magenta),"actual launcher center, top line, open state "+JSON.stringify(a)+" expected "+x+" actualWidth "+w.width+" implicit "+w.implicitWidth+" owner "+p.left+" dock "+JSON.stringify(p.dockDefault)))return;
       console.info("TOP_DOCK_OWNER_RECEIPT",h.index,a.x,a.y,p.capturedLauncher.face.x,p.capturedLauncher.face.width,w.width,w.height);
       if(w===cpu){
          const system=h.find(w.contentItem,"cpuPlusSystemModeButton"),art=h.find(system,"apolloConsoleArtwork");
          if(!art||!art.artworkReady)return;
          const prior=w.selectedModeIndex;
          if(!h.check(h.click(system)&&w.selectedModeIndex===3&&art.artworkState==="open"&&String(art.source).endsWith("/assets/icons/apollo-console-open.svg"),"real CPU SYSTEM mode selects canonical open artwork"))return;
          w.selectMode(prior);
       }
       h.frozenX=p.left;h.capture(row,"top-family-dock-"+h.index,2);return;}
    if(h.stage===2){row.x+=30;if(!h.check(w.placementOwner.left===h.frozenX,"live row reflow leaves open default stationary"))return;
       if(!h.check(p.reset(),"explicit reset captures current real dock"))return;h.stage++;return;}
    if(h.stage===3){const a=h.actual(w),target=h.expected(w,h.face(launcher));
       if(!h.check(a.x===target&&p.left===target&&p.capturedLauncher.face.x===h.face(launcher).x,"reset actual current launcher after reflow"))return;
       if(!h.check(p.request(w.screen.name,Math.max(0,p.left-35),Math.max(0,p.top+25)),"explicit owner drag placement"))return;h.stage++;return;}
    if(h.stage===4){const a=h.actual(w),r=p.requestedPosition,old=a.x;row.x+=20;if(!h.check(p.custom&&a.x===r.x&&a.y===r.y&&p.left===old,"custom overrides live anchor"))return;if(w===weather){w.contextTerminalRequested=true;if(!h.check(!p.supported&&p.custom&&p.left===old,"terminal purpose hold remains"))return;w.contextTerminalRequested=false;}
       if(!h.check(p.reset(),"recover default"))return;h.stage++;return;}
    if(h.stage===5){if(w===cpu||w===weather){const ok=w===cpu?w.requestSizeTick(100):w.requestChassisSize("fullscreen");if(!h.check(ok,"actual fullscreen size"))return;h.stage=6;return;}if(!h.check(h.click(b)&&!w.menuOpen,"actual close"))return;h.finish();return;}
    if(h.stage===6){if(!h.check(!p.useDockAnchor&&p.left===p.defaultOrigin.x&&w.margins.right===w.chassisRightMargin,"special fullscreen edge stays exact"))return;
       const ok=w===cpu?w.requestSizeTick(33):w.requestChassisSize("compact");if(!h.check(ok,"return normal"))return;h.stage++;return;}
    if(h.stage===7){if(!h.check(p.useDockAnchor&&p.dockDefault?.ok&&h.actual(w).x===h.expected(w,p.capturedLauncher.face),"normal size reuses captured anchor"))return;if(!h.check(h.click(b)&&!w.menuOpen,"actual close"))return;h.finish();}
 }}
 function finish(){index++;stage=0;if(index>=windows.length){console.info("TOP_DOCK_FAMILY_NATIVE_PASS");Qt.quit();}}
}
