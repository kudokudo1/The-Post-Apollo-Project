import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"
import "modules" as Modules
ShellRoot{
 id:h;property int step:0;property double started:0;property double stopped:0;property var original:null;property bool running:false;property int ticks:0
 PanelWindow{screen:Quickshell.screens[0];anchors{top:true;left:true}implicitWidth:220;implicitHeight:70;Modules.Network{id:dock;networkWindow:panel}}
 NetworkW{id:panel;screen:Quickshell.screens[0];networkSource:dock;menuOpen:true;selectedMode:"wifi"}
 TestEvent{id:pointer}
 function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children??[]){const r=find(c,n);if(r)return r}return null}
 function get(n){return find(panel.contentItem,n)}
 function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
 function check(ok,msg){if(!ok){console.error("NETWORK_CONTINUOUS_SCAN_FAIL",step,msg);Qt.exit(1)}return ok}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
    if(h.running)return;h.running=true;try{
      if(++ticks>240){check(false,"timeout");return}
      const owner=dock.wifiActions,device=dock.wifiObservedDevice,button=get("networkWifiScan");
      if(step===0){if(!device||!button)return;if(!check(!device.scannerEnabled&&!owner.scanActive&&click(button),"actual user starts real scanner"))return;started=Date.now();step++;return}
      if(step===1){if(!dock.wifiObservedNetworks.length)return;original=dock.wifiObservedNetworks[0];if(!check(owner.scanConfirmed&&owner.scanActive&&device.scannerEnabled&&button.labelText==="STOP SCAN","confirmed ongoing native scanner"))return;step++;return}
      if(step===2){
         if(!check(owner.scanActive&&device.scannerEnabled&&button.labelText==="STOP SCAN","scanner remains continuously enabled until explicit stop"))return;
         if(Date.now()-started<22000||dock.wifiObservedNetworks.length<2||original.signalStrength<.80)return;
         if(!check(owner.displayRows.length===2&&owner.displayRows[0].native===original&&owner.rowTarget(owner.displayRows[0])?.signalStrength>=.80&&owner.displayRows[1].name==="Fixture refreshed access point","actual repeat NM scan populated fresh observations, stable original row identity and signal"))return;
         if(!check(click(button)&&!owner.scanActive&&!device.scannerEnabled,"explicit Stop Scan pointer"))return;
         stopped=Date.now();console.info("NETWORK_CONTINUOUS_STOP",stopped);step++;return;
      }
      if(step===3){if(!check(!owner.scanActive&&!device.scannerEnabled&&owner.displayRows.length===2&&owner.displayRows[0].signalStrength>=.80,"stopped scanner, latest real observations retained"))return;if(Date.now()-stopped<12000)return;console.info("NETWORK_CONTINUOUS_SCAN_PASS");Qt.quit()}
    }finally{h.running=false}
 }}
}
