import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"
import "modules" as Modules

ShellRoot{
    id:h
    property int step:0
    property int ticks:0
    property bool waiting:false
    property int managerCalls:0
    property int wifiCalls:0
    property int btConnectCalls:0
    property int btDisconnectCalls:0
    TestEvent{id:pointer}
    QtObject{id:saved;property string name:"Fictional saved network";property bool known:true;property bool connected:false;property bool stateChanging:false;property real signalStrength:.74}
    QtObject{id:unknown;property string name:"Fictional unconfigured network";property bool known:false;property bool connected:false;property bool stateChanging:false;property real signalStrength:.41}
    QtObject{id:wire;property string name:"fictional-wired";property bool connected:true}
    QtObject{
        id:paired;property string name:"Fictional paired device";property bool connected:false;property bool paired:true;property bool blocked:false;property bool pairing:false
        function connect(){h.btConnectCalls++;connected=true}
        function disconnect(){h.btDisconnectCalls++;connected=false}
    }
    QtObject{id:unpaired;property string name:"Fictional unpaired device";property bool connected:false;property bool paired:false;property bool blocked:false;property bool pairing:false}
    QtObject{id:adapter;property string name:"Fictional adapter";property bool enabled:true;property var devices:({values:[paired,unpaired]})}
    QtObject{id:blue;property var defaultAdapter:adapter}
    QtObject{
        id:source
        property var wifiObservedDevice:({name:"fictional-wifi"})
        property var wifiObservedNetworks:[saved,unknown]
        property var wifiObservedActive:saved.connected?saved:null
        property bool wifiObservedEnabled:true
        property real observedWifiLinkMbps:144
        property var wiredObservedDevices:[wire]
        property bool ethernetSampleKnown:true
        property string ethernetObservedName:"fictional-wired"
        property bool ethernetObservedConnected:true
        property real ethernetObservedMbps:1000
        function requestConnectionManager(){h.managerCalls++;return true;}
        function requestWifiNetwork(network){if(network!==saved)return false;h.wifiCalls++;saved.connected=!saved.connected;return true;}
    }
    PanelWindow{
        screen:Quickshell.screens[0];anchors{top:true;left:true}
        implicitWidth:250;implicitHeight:70
        Modules.Network{id:dock;networkWindow:window}
    }
    NetworkW{id:window;screen:Quickshell.screens[0];networkSource:source;bluetoothSource:blue}
    // Also qualify the exact production source binding without interacting
    // with native networks, Bluetooth hardware, or the external editor.
    NetworkW{id:production;screen:Quickshell.screens[0];networkSource:dock}
    function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const r=find(c,n);if(r)return r;}return null;}
    function get(n){return find(window.contentItem,n);}
    function check(ok,why){if(!ok){console.error("NETWORK_UNIFIED_FAIL",step,why);waiting=true;Qt.callLater(()=>Qt.exit(1));}return ok;}
    function capture(name,next){waiting=true;if(!h.get("networkWindowFrame").grabToImage(img=>{img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png");waiting=false;step=next;}))h.check(false,"native frame capture");}
    function click(i){return !!i&&i.visible&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    Timer{interval:350;repeat:true;running:true;onTriggered:{
        if(h.waiting)return;if(++h.ticks>55){h.check(false,"timeout");return;}
        if(h.step===0){
            if(!h.check(!window.menuOpen&&dock.networkPollPaused&&h.click(dock)&&window.menuOpen&&window.selectedMode==="wifi"&&h.managerCalls===0,"actual dock left opens Wi-Fi and never launches editor"))return;h.step++;return;}
        if(h.step===1){
            const b=h.get("networkMode_bluetooth"),f=h.get("networkMode_wifi"),e=h.get("networkMode_ethernet"),a=h.get("networkDeviceAction_0"),u=h.get("networkDeviceAction_1");
            if(!h.check(b&&f&&e&&a&&u&&b.y<f.y&&f.y<e.y&&f.selected&&a.interactive&&!u.interactive&&h.get("networkWindowFrame").managed,"ordered real vertical modes, saved network action and unsaved refusal"))return;
            if(!h.check(h.click(u)&&h.wifiCalls===0&&h.click(a)&&h.wifiCalls===1&&saved.connected,"explicit saved network action only mock owner"))return;
            if(!h.check(h.click(h.get("networkManageConnections"))&&h.managerCalls===1,"explicit existing editor handoff mock only"))return;h.capture("network-wifi",2);return;}
        if(h.step===2){
            if(!h.check(h.get("networkDeviceAction_0").labelText==="DISCONNECT"&&h.click(h.get("networkDeviceAction_0"))&&h.wifiCalls===2&&!saved.connected&&h.click(h.get("networkMode_bluetooth")),"Wi-Fi disconnect and Bluetooth mode pointer"))return;h.step++;return;}
        if(h.step===3){
            const a=h.get("networkDeviceAction_0"),u=h.get("networkDeviceAction_1");
            if(!h.check(window.selectedMode==="bluetooth"&&h.get("networkMode_bluetooth").selected&&a.interactive&&!u.interactive&&!h.get("networkManageConnections").visible&&h.btConnectCalls===0,"Bluetooth observed pair only; mode switch has no side effects"))return;
            if(!h.check(h.click(a)&&h.btConnectCalls===1&&paired.connected,"explicit paired device connect synthetic only"))return;h.capture("network-bluetooth",4);return;}
        if(h.step===4){
            if(!h.check(h.click(h.get("networkDeviceAction_0"))&&h.btDisconnectCalls===1&&!paired.connected&&h.click(h.get("networkMode_ethernet")),"paired disconnect and Ethernet mode"))return;h.step++;return;}
        if(h.step===5){
            if(!h.check(window.selectedMode==="ethernet"&&h.get("networkModeStatus").text==="fictional-wired // LINK UP"&&h.get("networkDeviceList").count===1&&!h.get("networkDeviceAction_0").visible,"Ethernet real observed information without invented action"))return;
            source.ethernetSampleKnown=false;h.step++;return;}
        if(h.step===6){
            if(!h.check(h.get("networkModeStatus").text==="WIRED LINK SAMPLE UNAVAILABLE"&&h.click(h.get("networkManageConnections"))&&h.managerCalls===2,"unknown wired observation and explicit manager"))return;
            h.waiting=true;if(!h.get("networkWindowFrame").grabToImage(img=>{img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/network-unified.png");h.waiting=false;h.step++;}))h.check(false,"native frame capture");return;}
        if(h.step===7){
            if(!h.check(h.click(h.get("managedHeaderClose"))&&!window.menuOpen,"standard actual PA header close"))return;
            pointer.mouseClick(dock,dock.width/2,dock.height/2,Qt.RightButton,Qt.NoModifier,0);
            if(!h.check(h.click(dock)&&window.menuOpen&&window.selectedMode==="ethernet"&&h.managerCalls===2,"existing right-click dock toggles and opens Ethernet; no external launch"))return;
            console.info("NETWORK_UNIFIED_PASS");Qt.quit();}
    }}
}
