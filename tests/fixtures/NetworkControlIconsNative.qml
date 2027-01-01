import QtQuick
import QtTest
import Quickshell
import Quickshell.Networking as NM
import "widgets"
import "components"
import "modules" as Modules
ShellRoot{
 id:h
 property int stage:0;property int ticks:0;property bool saving:false;property int writes:0
 QtObject{id:backend;property bool wifiEnabled:true;property bool wifiHardwareEnabled:true;onWifiEnabledChanged:h.writes++}
 QtObject{id:device;property string name:"fixture";property bool scannerEnabled:false}
 QtObject{id:ap;property string name:"Fixture saved";property var device:h.dev;property int security:NM.WifiSecurityType.Open;property bool known:true;property bool connected:false;property bool stateChanging:false;property real signalStrength:.67;property var nmSettings:[{uuid:"01000000-0000-4000-8000-000000000001"}]}
 readonly property var dev:device
 Modules.NetworkWifiActions{id:owner;backend:backend;device:device;networks:source.wifiObservedNetworks;contextActive:window.menuOpen}
 QtObject{id:source;property var wifiActions:owner;property var wifiObservedDevice:device;property var wifiObservedNetworks:[ap];property bool wifiObservedEnabled:backend.wifiEnabled;property var wifiObservedActive:null;property real observedWifiLinkMbps:-1;property var wiredObservedDevices:[];property bool ethernetSampleKnown:true;property bool ethernetObservedConnected:false;property string ethernetObservedName:"";property real ethernetObservedMbps:-1}
 NetworkW{id:window;screen:Quickshell.screens[0];networkSource:source;menuOpen:true}
 // Exact dock source reference: plain Text and explicit text presentation.
 PanelWindow{
   screen:Quickshell.screens[0];anchors{bottom:true;left:true} implicitWidth:50;implicitHeight:50;visible:true
   TrashActionButton{id:compactProbe;visible:true;width:18;height:18;x:0;y:0}
   TrashActionButton{id:normalProbe;visible:true;width:34;height:34;x:16;y:16}
   Text{id:reference;anchors.centerIn:parent;text:"♻︎";font.pixelSize:20;color:Colors.white}
 }
 TestEvent{id:pointer}
 function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const x of i.children??[]){const v=find(x,n);if(v)return v;}return null}
 function get(n){return find(window.contentItem,n)}
 function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
 function check(ok,msg){if(!ok){console.error("NETWORK_CONTROL_ICONS_FAIL",stage,msg);Qt.exit(1)}return ok}
 function capture(i,name,next){if(!i){check(false,name+" missing");return;}saving=true;i.grabToImage(img=>{if(!img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png")){h.check(false,"capture refused");return;}h.saving=false;h.stage=next;});}
 Timer{interval:180;repeat:true;running:true;onTriggered:{
  if(h.saving)return;if(++h.ticks>100){h.check(false,"timeout");return;}
  const radio=get("networkWifiRadio"),trash=get("networkDeviceTrash_0"),power=get("networkWifiPowerGlyph"),art=power?.parent,glyph=get("networkTrashRecycleGlyph")??trash?.labelItem,fix=Quickshell.env("PA_EXPECT_FIXED")==="1";
  if(h.stage===0){if(!radio||!trash||!power)return;
   if(!h.check([compactProbe,normalProbe].every(b=>Math.abs(b.hashGlow.safeSource.mapToItem(b,0,b.hashGlow.safeSource.height/2).y-b.height/2-2)<.6),"same 2px center offset at compact and normal sizes"))return;if(!h.check(radio.redActionFace&&radio.label==="OFF"&&!get("networkWifiRadioLegend")&&power.font.pixelSize===20&&trash.available,"real OFF and recoverable Trash controls"))return;
   if(fix&&!h.check(radio.contentGlowSource===null&&!radio.contentGlowEnabled&&trash.contentGlowSource===null&&!trash.contentGlowEnabled&&glyph.text==="♻︎"&&glyph.contentWidth>0&&glyph.contentHeight>0&&Math.abs(glyph.mapToItem(trash,0,glyph.height/2).y-trash.height/2-2)<.6&&Qt.colorEqual(glyph.color,Colors.white)&&(Quickshell.env("PA_EXPECT_RHI")!=="1"||art.layer.enabled&&trash.hashGlow?.safeSource===glyph),"single native sources and actual Trash glyph fallback"))return;h.capture(radio,"radio-off-button",1);return;}
  if(h.stage===1){h.capture(art,"radio-off-face",2);return;}
  if(h.stage===2){h.capture(trash,"trash-button",3);return;}
  if(h.stage===3){h.capture(glyph,"trash-face",4);return;}
  if(h.stage===4){h.capture(reference,"trash-dock-reference",46);return;}
  if(h.stage===46){trash.hashGlow.stateOpacity=0;h.stage=47;return;}
  if(h.stage===47){h.capture(trash,"trash-off",48);return;}
  if(h.stage===48){trash.hashGlow.stateOpacity=Qt.binding(()=>trash.effectiveContentGlowOpacity);h.stage=41;return;}
  if(h.stage===41){pointer.mouseMove(trash,trash.width/2,trash.height/2,0,Qt.NoButton,Qt.NoModifier);h.stage=42;return;}
  if(h.stage===42){if(!h.check(trash.hovered&&Qt.colorEqual(glyph.color,Colors.red)&&Qt.colorEqual(trash.fillColor,Colors.yellow)&&Qt.colorEqual(trash.activeBorderColor,Colors.red)&&Qt.colorEqual(trash.contentGlowColor,Colors.red)&&Qt.colorEqual(trash.hashGlow.resolvedGlowColor,Colors.red),"real Trash hover red glyph/rim/hash on unchanged yellow face"))return;h.capture(trash,"trash-hover",421);return;}
  if(h.stage===421){h.capture(glyph,"trash-hover-face",49);return;}
  if(h.stage===49){trash.hashGlow.stateOpacity=0;h.stage=50;return;}
  if(h.stage===50){h.capture(trash,"trash-hover-off",51);return;}
  if(h.stage===51){trash.hashGlow.stateOpacity=Qt.binding(()=>trash.effectiveContentGlowOpacity);h.stage=43;return;}
  if(h.stage===43){if(!h.check(pointer.mousePress(trash,trash.width/2,trash.height/2,Qt.LeftButton,Qt.NoModifier,0),"real Trash press"))return;h.stage=44;return;}
  if(h.stage===44){if(!h.check(trash.pressed&&Qt.colorEqual(trash.fillColor,Colors.magenta)&&Qt.colorEqual(glyph.color,Colors.black),"standard nondestructive red press"))return;h.capture(trash,"trash-press",45);return;}
  if(h.stage===45){pointer.mouseMove(radio,radio.width/2,radio.height/2,20,Qt.LeftButton,Qt.NoModifier);h.stage=451;return;}
  if(h.stage===451){pointer.mouseRelease(radio,radio.width/2,radio.height/2,Qt.LeftButton,Qt.NoModifier,0);h.stage=5;return;}
  if(h.stage===5){if(!h.check(!trash.pressed&&window.burnContext===null,"cancelled Trash press opens no review "+JSON.stringify([trash.pressed,!!window.burnContext])))return;if(!h.check(h.click(radio)&&!backend.wifiEnabled&&h.writes===1&&radio.label==="ON"&&get("networkWifiRadioLegend")?.text==="ON","actual radio OFF pointer"))return;h.stage++;return;}
  if(h.stage===6){h.capture(radio,"radio-on-button",7);return;}
  if(h.stage===7){if(!h.check(h.click(radio)&&backend.wifiEnabled&&h.writes===2&&radio.label==="OFF"&&!get("networkWifiRadioLegend"),"actual radio ON pointer"))return;h.stage++;return;}
  if(h.stage===8){h.capture(radio,"radio-off-after-toggle",9);return;}
  if(h.stage===9){h.capture(art,"radio-off-face-after-toggle",10);return;}
  if(h.stage===10){console.info("NETWORK_CONTROL_ICONS_PASS");Qt.quit()}
 }}
}
