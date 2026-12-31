import QtQuick
import QtTest
import Quickshell
import qs.components as Components
import "widgets"
ShellRoot{
    id:h
    property int phase:0
    property int ticks:0
    property int saves:0
    property var receipt:null
    property bool capturing:false
    property var profile:({"id": "01000000-0000-4000-8000-000000000001", "version": "42", "path": "/org/freedesktop/NetworkManager/Settings/23", "owner": ":1.23", "name": "Synthetic lab", "type": "wifi", "ssid": "Synthetic lab", "security": "wpa-psk", "hidden": true, "active": true, "passwordEditable": true, "autoconnect": true, "priority": 0, "ipv4": {"method": "auto", "addresses": [], "gateway": "", "dns": [], "ignoreAutoDns": false, "editable": true}, "ipv6": {"method": "auto", "addresses": [], "gateway": "", "dns": [], "ignoreAutoDns": false, "editable": true}, "general": {"allUsers": true, "allUsersEditable": true, "vpnEnabled": false, "vpnId": "", "vpnEditable": true, "vpnCount": 0, "zone": "", "metered": 0, "autoconnectRetries": -1}, "link": {"type": "wifi", "interfaceName": "", "mode": "infrastructure", "band": "", "channel": 0, "hidden": true, "mtu": 0, "bssid": "", "macAddress": "", "clonedMac": "", "ssid": "Synthetic lab", "ssidEditable": true, "editableFields": ["mode", "band", "channel", "bssid", "interfaceName", "macAddress", "clonedMac", "hidden", "mtu", "ssid"], "bandChannels": {"bg": [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14], "a": [7, 8, 9, 11, 12, 16, 34, 36, 38, 40, 42, 44, 46, 48, 50, 52, 56, 58, 60, 64, 100, 104, 108, 112, 116, 120, 124, 128, 132, 136, 140, 149, 152, 153, 157, 160, 161, 165, 183, 184, 185, 187, 188, 192, 196]}}, "securityDetails": {"keyManagement": "wpa-psk", "passwordEditable": true, "enterpriseConfigured": false, "enterprise": {"enabled": false, "editable": true, "reason": "", "availableMethods": ["tls", "pwd", "fast", "ttls", "peap"], "method": "", "identity": "", "anonymousIdentity": "", "phase2Auth": "", "phase2Eap": "", "phase2Options": {"ttls": {"auth": ["pap", "chap", "mschap", "mschapv2"], "eap": ["md5", "mschapv2", "gtc"]}, "peap": {"auth": ["mschapv2", "gtc"], "eap": []}, "fast": {"auth": ["mschapv2", "gtc"], "eap": []}}, "systemCaCerts": false, "domainSuffixMatch": "", "domainMatch": "", "caCertConfigured": false, "clientCertConfigured": false, "privateKeyConfigured": false, "pacConfigured": false, "fastProvisioning": "", "passwordEditable": true, "privateKeyPasswordEditable": true}, "applicable": true}, "proxy": {"method": 0, "browserOnly": false, "pacUrl": "", "pacUrlConfigured": false, "pacUrlEditable": true, "pacScriptConfigured": false, "pacScriptEditable": true, "editable": true}, "dcb": {"applicable": false, "configured": false, "enabled": false, "editable": false, "fields": {"app-fcoe-flags": 0, "app-fcoe-mode": "fabric", "app-fcoe-priority": -1, "app-fip-flags": 0, "app-fip-priority": -1, "app-iscsi-flags": 0, "app-iscsi-priority": -1, "priority-bandwidth": [0, 0, 0, 0, 0, 0, 0, 0], "priority-flow-control": [0, 0, 0, 0, 0, 0, 0, 0], "priority-flow-control-flags": 0, "priority-group-bandwidth": [0, 0, 0, 0, 0, 0, 0, 0], "priority-group-flags": 0, "priority-group-id": [0, 0, 0, 0, 0, 0, 0, 0], "priority-strict-bandwidth": [0, 0, 0, 0, 0, 0, 0, 0], "priority-traffic-class": [0, 0, 0, 0, 0, 0, 0, 0]}}, "ipv4Options": {"editable": true, "neverDefault": false, "mayFail": true, "ignoreAutoRoutes": false, "routeMetric": -1}, "ipv6Options": {"editable": true, "neverDefault": false, "mayFail": true, "ignoreAutoRoutes": false, "routeMetric": -1}})
    QtObject{id:wifi;property string name:"Synthetic lab";property bool known:true;property bool connected:true;property bool stateChanging:false;property real signalStrength:.6;property var nmSettings:[{uuid:h.profile.id}]}
    QtObject{id:source;property var wifiActions:null;property var wifiObservedDevice:({name:"fixture0"});property var wifiObservedNetworks:[wifi];property bool wifiObservedEnabled:true;property var wifiObservedActive:wifi;property real observedWifiLinkMbps:144;property var wiredObservedDevices:[];property bool ethernetSampleKnown:true;property bool ethernetObservedConnected:false;property string ethernetObservedName:"";property real ethernetObservedMbps:-1;function requestConnectionManager(){return false}}
    QtObject{id:fixture
        function submit(r,done){
            if(r.action==="list"){done({ok:true,owner:h.profile.owner,profiles:[h.profile],vpnProfiles:[],firewallZones:[],devices:[{name:"fixture0",path:"/device/7",managed:true,ready:true,permanentMac:"02:12:34:56:78:90"},{name:"unmanaged",path:"/device/8",managed:false,ready:false,permanentMac:"02:10:20:30:40:50"}]});return;}
            if(r.action==="edit"&&r.id===h.profile.id&&r.owner===h.profile.owner&&r.path===h.profile.path&&r.version===h.profile.version){h.saves++;h.receipt=r.draft;h.profile=Object.assign({},h.profile,r.draft,{version:"43",ssid:r.draft.link.ssid,link:Object.assign({},h.profile.link,r.draft.link)});done({ok:true,profile:h.profile,notice:"SAVED PROFILE"});return;}
            done({ok:false,notice:"REFUSED"})
        }
    }
    NetworkW{id:window;screen:Quickshell.screens[0];networkSource:source;profileTransport:fixture;menuOpen:true}
    Item{parent:window.contentItem;visible:false;TestEvent{id:pointer}}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children??[]){const r=find(c,n);if(r)return r;}return null}
    function get(n){return find(window.contentItem,n)}
    function check(ok,label){if(!ok){console.error("NETWORK_WIFI_LINK_FAIL",phase,label);Qt.exit(1);}return ok;}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function reveal(i){const sc=get("networkProfileEditor");if(!sc||!i)return false;const pos=i.mapToItem(sc.contentItem,0,0);sc.contentY=Math.max(0,Math.min(sc.contentHeight-sc.height,pos.y-sc.height/2));return true}
    function option(n,i){const box=get(n);return box?find(box.popup?.contentItem,n+"Option_"+i)??find(box.popup?.contentItem?.contentItem,n+"Option_"+i):null}
    function enter(i,text){if(!click(i)||!i.activeFocus)return false;i.selectAll();i.remove(i.selectionStart,i.selectionEnd);i.insert(0,text);return i.text===text}
    Timer{interval:180;repeat:true;running:true;onTriggered:{
        if(h.capturing)return;if(++h.ticks>180){h.check(false,"timeout");return}
        const q=h.get("networkWifiLinkSettings"),save=h.get("networkProfileSave");
        if(h.phase===0){const g=h.get("networkDeviceGear_0");if(!g)return;if(h.check(h.click(g),"actual gear"))h.phase++;return;}
        if(h.phase===1){const t=h.get("networkProfileTab_link");if(!t)return;if(h.check(h.click(t),"actual Wi-Fi tab"))h.phase++;return;}
        if(h.phase===2){const i=h.get("networkWifiSsidInput");if(!i||!q)return;if(!h.check(i.text==="Synthetic lab"&&h.enter(i,"Wire café")&&q.draft.ssid==="Wire café","actual editable SSID and UTF8 draft"))return;h.reveal(h.get("networkWifiModeCombo"));h.phase++;return;}
        if(h.phase===3){if(h.check(h.click(h.get("networkWifiModeCombo")),"mode dropdown"))h.phase++;return;}
        if(h.phase===4){const o=h.option("networkWifiModeCombo",2);if(!o)return;if(!h.check(h.click(o)&&q.draft.mode==="ap"&&!h.get("networkWifiBssidInput").enabled,"actual access-point mode and dependent client BSSID"))return;h.phase++;return;}
        if(h.phase===5){if(h.check(h.click(h.get("networkWifiModeCombo")),"mode dropdown again"))h.phase++;return;}
        if(h.phase===6){const o=h.option("networkWifiModeCombo",0);if(!o)return;if(!h.check(h.click(o)&&q.draft.mode==="infrastructure"&&h.get("networkWifiBssidInput").enabled,"return to client mode"))return;h.reveal(h.get("networkWifiBandCombo"));h.phase++;return;}
        if(h.phase===7){if(h.check(h.click(h.get("networkWifiBandCombo")),"band dropdown"))h.phase++;return;}
        if(h.phase===8){const o=h.option("networkWifiBandCombo",1);if(!o)return;if(!h.check(h.click(o)&&q.draft.band==="bg","actual 2.4 GHz band"))return;h.reveal(h.get("networkWifiChannelCombo"));h.phase++;return;}
        if(h.phase===9){if(h.check(h.click(h.get("networkWifiChannelCombo")),"channel dropdown"))h.phase++;return;}
        if(h.phase===10){const o=h.option("networkWifiChannelCombo",6);if(!o)return;if(!h.check(h.click(o)&&q.draft.channel===6,"libnm channel 6 selected"))return;h.reveal(h.get("networkWifiBssidInput"));h.phase++;return;}
        if(h.phase===11){const i=h.get("networkWifiBssidInput");if(!h.check(h.enter(i,"01:00:00:00:00:00")&&!q.valid&&!save.available,"multicast BSSID refused before save"))return;if(!h.check(h.enter(i,"02:AA:BB:CC:DD:EE")&&q.valid,"actual valid BSSID"))return;h.reveal(h.get("networkWifiDeviceCombo"));h.phase++;return;}
        if(h.phase===12){if(!h.check(q.deviceItems.length===2&&h.click(h.get("networkWifiDeviceCombo")),"only actual managed adapter choices plus any"))return;h.phase++;return;}
        if(h.phase===13){const o=h.option("networkWifiDeviceCombo",1);if(!o)return;if(!h.check(h.click(o)&&q.draft.interfaceName==="fixture0"&&q.draft.macAddress==="02:12:34:56:78:90","exact observed device binding"))return;h.reveal(h.get("networkWifiClonedMacCombo"));h.phase++;return;}
        if(h.phase===14){if(h.check(h.click(h.get("networkWifiClonedMacCombo")),"clone policy dropdown"))h.phase++;return;}
        if(h.phase===15){const o=h.option("networkWifiClonedMacCombo",6);if(!o)return;if(!h.check(h.click(o)&&!q.valid&&!save.available,"manual clone requires valid address"))return;h.reveal(h.get("networkWifiManualMacInput"));h.phase++;return;}
        if(h.phase===16){const i=h.get("networkWifiManualMacInput");if(!h.check(h.enter(i,"02:AA:BB:CC:DD:EF")&&q.valid&&q.draft.clonedMac==="02:AA:BB:CC:DD:EF","native manual cloned MAC"))return;h.reveal(h.get("networkWifiMtuInput"));h.phase++;return;}
        if(h.phase===17){const i=h.get("networkWifiMtuInput");if(!h.check(h.enter(i,"1420")&&q.draft.mtu===1420&&q.valid&&h.saves===0,"explicit MTU, no implicit write"))return;h.reveal(h.get("networkWifiMtuAutomatic"));h.phase++;return;}
        if(h.phase===18){if(!h.check(h.click(h.get("networkWifiMtuAutomatic"))&&q.draft.mtu===0,"automatic MTU actual action"))return;h.reveal(h.get("networkWifiMtuInput"));h.phase++;return;}
        if(h.phase===19){if(!h.check(h.enter(h.get("networkWifiMtuInput"),"1420")&&save.available,"valid exact draft enables SD save"))return;h.reveal(save);h.phase++;return;}
        if(h.phase===20){if(!h.check(h.click(save)&&h.saves===1&&save.saved&&h.profile.version==="43","explicit acknowledged exact Save"))return;
            const d=h.receipt.link;if(!h.check(d.ssid==="Wire café"&&d.mode==="infrastructure"&&d.band==="bg"&&d.channel===6&&d.bssid==="02:AA:BB:CC:DD:EE"&&d.interfaceName==="fixture0"&&d.macAddress==="02:12:34:56:78:90"&&d.clonedMac==="02:AA:BB:CC:DD:EF"&&d.mtu===1420&&h.profile.active,"all fields and original active state retained"))return;
            h.reveal(h.get("networkWifiSsidInput"));h.capturing=true;h.get("networkWindowFrame").grabToImage(img=>{if(!img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/network-wifi-link.png")){h.check(false,"native screenshot");return}h.capturing=false;h.phase++;});return;}
        if(h.phase===21){if(!h.check(h.get("networkWifiSsidInput").text==="Wire café"&&q.value("channel",0)===6&&q.value("clonedMac","")==="02:AA:BB:CC:DD:EF"&&h.saves===1,"acknowledged profile visible readback"))return;console.info("NETWORK_WIFI_LINK_PASS");Qt.quit();}
    }}
}
