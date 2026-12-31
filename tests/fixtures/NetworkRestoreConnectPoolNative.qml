import QtQuick
import QtTest
import Quickshell
import Quickshell.Networking as NM
import "widgets"
import "modules" as Modules
ShellRoot {
    id:h
    property int phase:0
    onPhaseChanged:console.info("NETWORK_POOL_RECONNECT_PHASE",phase)
    property int ticks:0
    property int rounds:0
    property int restoreCount:0
    property int plans:0
    property int activations:0
    property int liveRequests:0
    property int waiter:0
    property var extra:[]
    property var restored:null
    readonly property string uuid:"01000000-0000-4000-8000-000000000001"
    readonly property string devicePath:"/org/freedesktop/NetworkManager/Devices/7"
    readonly property var trashRow:({id:uuid,path:"/org/freedesktop/NetworkManager/Settings/23",owner:":1.23",version:"43",type:"wifi",name:"Fixture 2.4",ssid:"Fixture 2.4",security:"wpa-psk",passwordEditable:true,active:false,trashState:"TRASHED",trashCanRestore:true,trashCanBurn:true})
    property var trashed:[trashRow]
    TestEvent{id:pointer}
    QtObject{id:backend;property bool wifiEnabled:true;property bool wifiHardwareEnabled:true}
    QtObject{id:device;property string name:"fixturewifi";property bool scannerEnabled:false}
    component AP:QtObject{
        required property string name
        property var device:null
        property bool known:false
        property bool connected:false
        property bool stateChanging:false
        property real signalStrength:.72
        property int security:NM.WifiSecurityType.Wpa2Psk
        property var nmSettings:[]
        signal connectionFailed(int reason)
        function connect(){h.liveRequests++;h.fail("native activation bypassed admission");}
        function disconnect(){h.liveRequests++;h.fail("unrequested disconnect");}
        function connectWithPsk(s){h.liveRequests++;h.fail("credential activation bypassed admission");}
    }
    AP{id:five;name:"Fixture 5";device:device;known:true;connected:true;signalStrength:.91}
    AP{id:two;name:"Fixture 2.4";device:device;signalStrength:.45}
    Component{id:apFactory;AP{device:device}}
    QtObject{id:transport
        function submit(req,done){
            if(req.action==="list-trash"){done({ok:true,owner:":1.23",trashedProfiles:h.trashed,trashMissingCount:0});return;}
            if(req.action==="list"){done({ok:true,owner:":1.23",profiles:h.restored?[h.restored]:[],trashedProfiles:h.trashed,devices:[]});return;}
            if(req.action==="restore"){
                if(!h.trashed.length||req.id!==h.uuid||req.version!=="43"||req.owner!==":1.23"||req.path!==h.trashRow.path||req.confirmed!==true){h.fail("wrong manual restore receipt");done({ok:false});return;}
                h.restoreCount++;
                h.restored=Object.assign({},h.trashRow,{version:"44",autoconnect:true,active:false,trash:false});
                delete h.restored.trashState;delete h.restored.trashCanRestore;delete h.restored.trashCanBurn;
                h.trashed=[];two.known=true;two.nmSettings=[{uuid:h.uuid}];
                done({ok:true,profile:h.restored,notice:"EXACT MANUAL RESTORE"});return;
            }
            if(req.action==="plan-wifi-connect"){
                h.plans++;
                if(req.ssid!==two.name||req.deviceName!==device.name||!h.restored||req.security!=="personal"){h.fail("incorrect reconnect plan");done({ok:false});return;}
                planSettle.callback=done;planSettle.restart();return;
            }
            if(req.action==="activate"){
                if(req.id!==h.uuid||req.owner!==":1.23"||req.version!=="44"||req.device!==h.devicePath||req.path!==h.trashRow.path){h.fail("wrong restored activation receipt");done({ok:false});return;}
                h.activations++;if(h.activations>1){h.fail("duplicate activation");done({ok:false});return;}
                // Real synthetic native observation changes arrive on a later frame.
                two.stateChanging=true;
                settle.callback=done;settle.restart();return;
            }
            if(req.action==="restore-for-connect"){h.fail("already manually restored; duplicate restore");done({ok:false});return;}
            h.fail("unexpected network mutation "+req.action);done({ok:false});
        }
    }
    Timer{id:planSettle;interval:180;property var callback:null;onTriggered:{const cb=callback;callback=null;cb({ok:true,route:"activate",device:h.devicePath,deviceActive:true,profile:h.restored});}}
    Timer{id:settle;interval:280;property var callback:null;onTriggered:{
        five.connected=false;two.connected=true;two.stateChanging=false;
        h.restored=Object.assign({},h.restored,{active:true});
        const cb=callback;callback=null;cb({ok:true,profile:h.restored,notice:"EXACT CONNECTED"});
    }}
    Modules.NetworkWifiActions{id:owner;backend:backend;device:device;networks:source.wifiObservedNetworks;requireProfileAdmission:true;admissionTransport:transport;contextActive:net.menuOpen&&net.selectedMode==="wifi"}
    QtObject{id:source
        property var wifiActions:owner
        property var wifiObservedDevice:device
        property var wifiObservedNetworks:[five,two].concat(h.extra)
        property bool wifiObservedEnabled:true
        property var wifiObservedActive:two.connected?two:five.connected?five:null
        property real observedWifiLinkMbps:144
        property var wiredObservedDevices:[]
        property bool ethernetSampleKnown:true
        property bool ethernetObservedConnected:false
        property string ethernetObservedName:""
        property real ethernetObservedMbps:-1
        function requestWifiNetwork(n){return owner.request(n)}
    }
    Modules.Trash{id:trash;screen:Quickshell.screens[0];menuOpen:true;activeMode:"trash";networkProfileTransport:transport}
    NetworkW{id:net;screen:Quickshell.screens[0];networkSource:source;profileTransport:transport;menuOpen:false}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children??[]){const x=find(c,n);if(x)return x;}return null}
    function findAny(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children??[]){const x=findAny(c,n);if(x)return x;}return null}
    function get(n){return find(net.contentItem,n)}
    function trashGet(n){return find(trash.contentItem,n)}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function fail(reason){timer.stop();console.error("NETWORK_POOL_RECONNECT_FAIL",phase,reason);Qt.callLater(()=>Qt.exit(1));}
    function check(ok,why){if(!ok)fail(why);return ok;}
    function makeRows(prefix,count){const made=[];for(let i=0;i<count;i++)made.push(apFactory.createObject(h,{name:prefix+" "+i,signalStrength:((i%8)+1)/10}));return made;}
    Timer{id:timer;interval:180;repeat:true;running:true;onTriggered:{
        if(++h.ticks>200){h.fail("timeout");return;}
        if(h.phase===0){
            if(!trash.networkLoaded||!h.trashGet("trashSourceFilter_network"))return;
            if(!h.check(h.click(h.trashGet("trashSourceFilter_network")),"actual global Trash NET filter"))return;
            h.phase++;return;
        }
        if(h.phase===1){
            const button=h.trashGet("trashNetworkRestore_"+h.uuid);if(!button)return;
            if(!h.check(h.click(button)&&h.restoreCount===0&&trash.networkArm?.id===h.uuid,"first manual restore arms exact record"))return;
            h.phase++;return;
        }
        if(h.phase===2){
            if(!h.check(h.click(h.trashGet("trashNetworkRestore_"+h.uuid))&&h.restoreCount===1&&h.trashed.length===0&&five.connected&&!two.connected,"manual global Restore retains current 5GHz"))return;
            trash.menuOpen=false;h.extra=h.makeRows("Scan first",48);net.menuOpen=true;h.phase++;return;
        }
        if(h.phase===9){net.menuOpen=true;h.phase++;return;}
        const list=h.get("networkDeviceList"),scan=h.get("networkWifiScan");
        if(!list||!scan)return;
        if(h.phase===3){
            if(!h.check(!list.reuseItems,"effect-rich ListView no longer reuses pooled texture-bearing rows"))return;
            if(!h.check(h.click(scan)&&device.scannerEnabled,"actual Scan button, no new activation"))return;
            h.phase++;return;
        }
        if(h.phase===4){
            // Drive real recycling, resizing and scan reordering while glow
            // descendants are active, then retire stale AP holders.
            if(h.rounds<10){
                const bottom=list.originY+Math.max(0,list.contentHeight-list.height);
                list.contentY=h.rounds%2===0?bottom:list.originY;
                net.customSizeTick=h.rounds%3===0?25:0;
                if(h.rounds===4||h.rounds===8)h.extra=h.makeRows("Scan refresh "+h.rounds,48);
                h.rounds++;return;
            }
            list.contentY=list.originY;net.customSizeTick=0;h.phase++;return;
        }
        if(h.phase===5){
            const button=h.get("networkDeviceAction_1");if(!button)return;
            const hash=h.findAny(button,"networkConnectionSatelliteHash");
            if(!h.check(hash&&hash.safeSource&&!hash.safeSource.layer.enabled,"actual single-source satellite no raw layer"))return;
            if(!h.check(five.connected&&!two.connected&&h.click(button),"actual restored 2.4GHz Connect while 5GHz active"))return;
            // The operator's repeated clicks during admission may not submit
            // any duplicate activation. They can still interact with the row.
            h.click(button);h.click(button);
            h.phase++;return;
        }
        if(h.phase===6){
            const saved=h.get("networkWifiUseSavedCredentials");if(!saved)return;
            if(!h.check(owner.needsPassword&&five.connected&&!two.connected&&h.plans===1&&h.activations===0,"repeat Connect does not disconnect incumbent before explicit credential choice"))return;
            const pt=saved.mapToItem(list.contentItem,0,0);list.contentY=Math.max(list.originY,Math.min(list.originY+Math.max(0,list.contentHeight-list.height),pt.y-list.height/2));
            h.phase=60;return;
        }
        if(h.phase===60){const saved=h.get("networkWifiUseSavedCredentials");if(!saved)return;if(!h.check(h.click(saved),"actual saved credential switch confirmation"))return;h.phase=61;return;}
        if(h.phase===61){
            if(owner.busy)return;
            if(!h.check(h.restoreCount===1&&h.plans===1&&h.activations===1&&h.liveRequests===0&&two.connected&&!five.connected,"exact one restore+activate and readback; no bypass"))return;
            list.contentY=list.originY+Math.max(0,list.contentHeight-list.height);h.extra=h.makeRows("After connect",20);net.customSizeTick=25;h.phase=7;return;
        }
        if(h.phase===7){net.customSizeTick=0;list.contentY=list.originY;h.extra=[];h.phase++;return;}
        if(h.phase===8){net.menuOpen=false;h.phase++;return;}
        if(h.phase===10){
            if(!h.check(two.connected&&h.restoreCount===1&&h.plans===1&&h.activations===1,"cold row rebuild does not activate again"))return;
            net.menuOpen=false;timer.stop();console.info("NETWORK_POOL_RECONNECT_PASS");Qt.callLater(()=>Qt.quit());return;
        }
    }}
}
