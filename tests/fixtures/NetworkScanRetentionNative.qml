import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"
import "modules" as Modules
ShellRoot{
    id:h
    property int stage:0
    property int ticks:0
    property var original:null
    property int admissionReads:0
    PanelWindow{screen:Quickshell.screens[0];anchors{top:true;left:true}
        implicitWidth:220;implicitHeight:70
        Modules.Network{id:dock;networkWindow:panel}
    }
    NetworkW{id:panel;screen:Quickshell.screens[0];networkSource:dock;menuOpen:true;selectedMode:"wifi"}
    TestEvent{id:pointer}
    // This fixture isolates actual native AP identity and scanner lifetime;
    // profile admission has its own private libnm integration tests.
    QtObject{id:admission;function submit(request,done){
        if(request.action!=="plan-wifi-connect"||request.ssid!==h.original?.name||request.deviceName!==dock.wifiObservedDevice?.name||request.security!=="personal"||request.profileIds.length!==0){h.fail("exact nonsecret retained AP admission request");return}
        h.admissionReads++;
        Qt.callLater(()=>done({ok:true,route:"native"}))
    }}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const x of i.children??[]){const r=find(x,n);if(r)return r;}return null}
    function get(n){return find(panel.contentItem,n)}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function fail(msg){console.error("NETWORK_SCAN_RETAIN_FAIL",stage,msg);Qt.exit(1)}
    Timer{interval:150;repeat:true;running:true;onTriggered:{
        if(++h.ticks>90){h.fail("timeout");return}
        if(h.stage===0){if(!dock.wifiObservedDevice||!h.get("networkWifiScan"))return;dock.wifiActions.admissionTransport=admission;if(!h.click(h.get("networkWifiScan"))){h.fail("scan pointer");return}h.stage++;return}
        if(h.stage===1){
            if(!dock.wifiObservedNetworks.length)return;
            h.original=dock.wifiObservedNetworks[0];
            if(!dock.wifiActions.personal(h.original)||!h.click(h.get("networkWifiScan"))){h.fail("secured AP or stop scan");return}h.stage++;return;
        }
        if(h.stage===2){
            if(dock.wifiObservedNetworks.length)return;
            if(dock.wifiActions.displayRows.length!==1||dock.wifiActions.rowTarget(dock.wifiActions.displayRows[0])!==h.original){h.fail("exact persistent native target after scanner hides AP");return}
            if(!h.click(h.get("networkDeviceAction_0"))||dock.wifiActions.pendingTarget!==h.original||h.admissionReads!==1){h.fail("retained secured AP exact admission");return}h.stage++;return;
        }
        if(h.stage===3){
            if(!dock.wifiActions.needsPassword||!h.get("networkWifiPassword"))return;
            if(!h.get("networkDeviceList")||!h.get("networkDeviceAction_0")){h.fail("list vanished during inline preflight");return}
            if(dock.wifiActions.status.indexOf("NOT CONNECTING")<0){h.fail("preflight dispatched");return}
            h.stage++;return;
        }
        if(h.stage===4){
            if(h.original!==null)return;
            if(dock.wifiActions.needsPassword||dock.wifiActions.rowTarget(dock.wifiActions.displayRows[0])){h.fail("retired AP must not accept credentials");return}
            console.info("NETWORK_SCAN_RETAIN_PASS");Qt.quit();
        }
    }}
}