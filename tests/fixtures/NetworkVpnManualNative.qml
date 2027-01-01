import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot {
    id:h
    property int stage:0
    property int ticks:0
    QtObject{id:source;property var wifiActions:null;property var wifiObservedDevice:null;property var wifiObservedNetworks:[];property bool wifiObservedEnabled:true;property var wifiObservedActive:null;property real observedWifiLinkMbps:0;property var wiredObservedDevices:[];property bool ethernetSampleKnown:false;property bool ethernetObservedConnected:false;property string ethernetObservedName:"";property real ethernetObservedMbps:0;property bool connectionEditorBusy:false;property string connectionEditorNotice:""}
    NetworkW{id:window;screen:Quickshell.screens[0];networkSource:source;menuOpen:true}
    TestEvent{id:pointer}
    function find(i,n,visibleOnly=true){if(!i)return null;if(i.objectName===n&&(!visibleOnly||i.visible))return i;for(const x of i.children??[]){const r=find(x,n,visibleOnly);if(r)return r}return null}
    function get(n,v=true){return find(window.contentItem,n,v)}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function fail(msg){console.error("NETWORK_VPN_MANUAL_UI_FAIL",stage,msg);Qt.exit(1)}
    function check(ok,msg){if(!ok)fail(msg);return ok}
    function chooseMode(mode){
        const b=get("networkMode_"+mode);if(!b)return false;b.forceActiveFocus();return click(b)
    }
    Timer{interval:180;repeat:true;running:true;onTriggered:{
        if(++h.ticks>250){h.fail("timeout");return}
        const session=get("networkVpnEditorSession",false),frame=get("networkWindowFrame",false),gear=get("networkExtraProfileGear_0"),add=get("networkAddProfile")
        if(!session||!frame)return
        if(h.stage===0){if(!get("networkMode_vpn-gp"))return;if(!h.check(h.chooseMode("vpn-gp"),"actual VPN rail pointer"))return;h.stage++;return}
        if(h.stage===1){if(!gear||!add)return;if(!h.check(window.selectedMode==="vpn-gp"&&add.interactive&&h.click(gear)&&frame.visible,"actual saved VPN Gear keeps frame visible"))return;h.stage++;return}
        if(h.stage===2){if(!session.busy||!session.editorReady)return;if(!h.check(frame.visible&&!frame.enabled&&!get("networkVpnOpeningOverlay"),"mapped provider yields layer without hiding Network frame"))return;h.stage++;return}
        if(h.stage===3){if(session.busy)return;if(!h.check(frame.visible&&frame.enabled&&session.status==="VPN EDIT CANCELLED","cancel no write"))return;h.stage++;return}
        if(h.stage===4){if(!gear)return;if(!h.check(h.click(gear),"reopen same exact Gear"))return;h.stage++;return}
        if(h.stage===5){if(session.busy)return;if(!h.check(session.status==="VPN CONFIGURATION SAVED // NEXT CONNECTION","exact saved Gear update"))return;h.stage++;return}
        if(h.stage===6){if(!window.extraReceipt||!get("networkExtraProfile_0")?.text.includes("Fixture renamed"))return;if(!h.check(h.chooseMode("vpn-openvpn"),"actual OpenVPN rail pointer"))return;h.stage++;return}
        if(h.stage===7){if(!add||!add.interactive||window.selectedMode!=="vpn-openvpn"||!window.extraReceipt)return;if(!h.check(h.click(add)&&frame.visible,"actual Add Network OpenVPN keeps frame visible"))return;h.stage++;return}
        if(h.stage===8){if(session.busy)return;if(!h.check(session.status==="VPN SAVED // INACTIVE","real provider Save inactive"))return;h.stage++;return}
        if(h.stage===9){if(!window.extraReceipt||!get("networkExtraProfile_0")?.text.includes("Fixture vpn-openvpn")||!add?.interactive)return;if(!h.check(h.click(add)&&frame.visible,"actual Add on pre-map failure keeps Network visible"))return;h.stage++;return}
        if(h.stage===10){if(session.busy)return;if(!h.check(frame.visible&&frame.enabled&&session.status==="INSTALLED VPN EDITOR UNAVAILABLE"&&!session.hold&&get("networkExtraProfile_0")?.text.includes("Fixture vpn-openvpn"),"failed launch restores usable dashboard and preserves saved row"))return;console.info("NETWORK_VPN_MANUAL_UI_PASS");Qt.quit()}
    }}
}
