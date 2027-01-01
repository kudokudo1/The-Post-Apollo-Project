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
    function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const x of i.children??[]){const r=find(x,n);if(r)return r}return null}
    function get(n){return find(window.contentItem,n)}
    function click(i){if(!i||!i.visible)return false;return pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function scrollTo(i){const f=get("vpnNativeFlickable");f.contentY=Math.max(0,Math.min(f.contentHeight-f.height,i.mapToItem(f.contentItem,0,0).y));}
    function fail(msg){console.error("NETWORK_VPN_NATIVE_MOUNTED_FAIL",stage,msg);Qt.exit(1)}
    Timer{interval:180;repeat:true;running:true;onTriggered:{
        if(++h.ticks>250){h.fail("timeout");return}
        const pane=h.get("networkNativeVpnPane"),frame=h.get("networkWindowFrame"),add=h.get("networkAddProfile")
        if(!pane||!frame)return
        if(h.stage===0){if(h.click(h.get("networkMode_vpn-gp")))h.stage++;return}
        if(h.stage===1){if(window.selectedMode!=="vpn-gp"||!add?.interactive)return;if(!h.click(h.get("networkExtraProfileGear_0")))return;h.stage++;return}
        if(h.stage===2){if(!pane.activeForm||pane.busy||!pane.fields.length)return;if(!frame.visible||!frame.enabled){h.fail("native Gear disappeared");return}
            const field=h.get("vpnNativeField_0");if(!field)return
            field.text="new.example.invalid";field.textEdited()
            const name=h.get("vpnNativeName");name.text="Fixture renamed";name.textEdited()
            h.scrollTo(h.get("vpnNativeReview"));h.stage++;return}
        if(h.stage===3){if(!h.click(h.get("vpnNativeReview")))return;h.stage++;return}
        if(h.stage===4){if(pane.busy)return;if(!pane.reviewed){h.fail(pane.status);return}h.scrollTo(h.get("vpnNativeSave"));h.stage++;return}
        if(h.stage===5){if(h.click(h.get("vpnNativeSave")))h.stage++;return}
        if(h.stage===6){if(pane.busy)return;if(pane.activeForm){h.fail(pane.status);return}if(!h.get("networkExtraProfile_0")?.text.includes("Fixture renamed"))return;if(h.click(h.get("networkMode_vpn-anyconnect")))h.stage++;return}
        if(h.stage===7){if(window.selectedMode!=="vpn-anyconnect"||!add?.interactive)return;if(h.click(add))h.stage++;return}
        if(h.stage===8){if(!pane.activeForm||pane.busy||!pane.fields.length)return;if(!frame.visible||!frame.enabled){h.fail("native Add disappeared");return}
            const field=h.get("vpnNativeField_0");if(!field)return
            field.text="vpn.example.invalid";field.textEdited()
            const name=h.get("vpnNativeName");name.text="Fixture native";name.textEdited()
            h.scrollTo(h.get("vpnNativeReview"));h.stage++;return}
        if(h.stage===9){if(h.click(h.get("vpnNativeReview")))h.stage++;return}
        if(h.stage===10){if(pane.busy)return;if(!pane.reviewed){h.fail(pane.status);return}h.scrollTo(h.get("vpnNativeSave"));h.stage++;return}
        if(h.stage===11){if(h.click(h.get("vpnNativeSave")))h.stage++;return}
        if(h.stage===12){if(pane.busy)return;if(pane.activeForm){h.fail(pane.status);return}if(!h.get("networkExtraProfile_0")?.text.includes("Fixture native"))return;console.info("NETWORK_VPN_NATIVE_MOUNTED_PASS");Qt.quit()}
    }}
}
