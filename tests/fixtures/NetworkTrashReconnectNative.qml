import QtQuick
import QtTest
import Quickshell
import Quickshell.Networking as NM
import "widgets"
import "modules" as Modules
ShellRoot{
    id:h
    property int stage:0
    property int ticks:0
    property int plans:0
    property int restores:0
    property int restoreReceipts:0
    property int credentialUpdates:0
    property int nativeA:0
    property int nativeB:0
    property var activations:[]
    property var pendingRestore:null
    property var rows:[]
    property var trashed:[]
    property string idA:"01000000-0000-4000-8000-000000000001"
    property string idA2:"02000000-0000-4000-8000-000000000002"
    readonly property string devicePath:"/org/freedesktop/NetworkManager/Devices/7"
    function row(id,version=1){return {id:id,path:"/org/freedesktop/NetworkManager/Settings/"+(id===idA?1:2),owner:":1.23",version:String(version),name:"Same saved profile",active:false,trash:true,passwordEditable:true,security:"wpa-psk"}}
    function putTrash(version){rows=[];trashed=[row(idA,version)];a.connected=false;a.known=false;a.nmSettings=[]}
    function doneRestore(success=true){
        const p=pendingRestore;pendingRestore=null;if(!p)return false;
        if(!success){p.callback({ok:false,notice:"RESTORE FAILED // REVIEW"});return true;}
        const restored=Object.assign({},p.row,{version:String(Number(p.row.version)+1),trash:false,active:false,autoconnect:true,ssid:"Fixture"});
        trashed=trashed.filter(r=>r.id!==restored.id);rows=rows.concat([restored]);a.known=true;a.nmSettings=[{uuid:restored.id}];
        p.callback({ok:true,profile:restored,notice:"EXACT RESTORE RECEIPT"});return true;
    }
    TestEvent{id:pointer}
    QtObject{id:backend;property bool wifiEnabled:true;property bool wifiHardwareEnabled:true}
    QtObject{id:device;property string name:"fixturewifi";property bool scannerEnabled:false}
    component FixtureNetwork:QtObject{
        required property string name
        property var device:null
        property bool known:false
        property bool connected:false
        property bool stateChanging:false
        property real signalStrength:.72
        property int security:NM.WifiSecurityType.Wpa2Psk
        property var nmSettings:[]
        signal connectionFailed(int reason)
        function connect(){if(name==="Fixture")h.nativeA++;else {h.nativeB++;known=true;connected=true;}}
        function disconnect(){connected=false}
        function connectWithPsk(value){h.nativeA++}
    }
    FixtureNetwork{id:a;name:"Fixture";device:device}
    FixtureNetwork{id:b;name:"Other network";device:device;security:NM.WifiSecurityType.Open}
    QtObject{id:transport
        function submit(req,done){
            if(req.action==="plan-wifi-connect"){
                h.plans++;
                if(Object.keys(req).length!==5||req.deviceName!=="fixturewifi"||!Array.isArray(req.profileIds)){h.check(false,"typed read-only plan");return;}
                if(req.ssid==="Other network"){done({ok:true,route:"native"});return;}
                if(req.ssid!=="Fixture"||req.security!==(a.security===NM.WifiSecurityType.Sae?"sae":"personal")){h.check(false,"exact network observation");return;}
                if(h.trashed.length>1){done({ok:true,route:"choose",device:h.devicePath,candidates:h.trashed,notice:"CHOOSE EXACT PROFILE"});return;}
                if(h.trashed.length===1){done({ok:true,route:"restore",device:h.devicePath,profile:h.trashed[0]});return;}
                if(h.rows.length===1&&b.connected){done({ok:true,route:"activate",device:h.devicePath,profile:h.rows[0]});return;}
                done({ok:true,route:"native"});return;
            }
            const lookup=list=>list.find(r=>r.id===req.id&&r.path===req.path&&r.owner===req.owner&&r.version===req.version);
            if(req.action==="restore-for-connect"&&req.confirmed===true){
                const exact=lookup(h.trashed);if(!exact||h.pendingRestore){h.check(false,"restore must use one exact candidate");return;}
                h.restores++;h.pendingRestore={row:exact,callback:done};return;
            }
            if(req.action==="password-for-connect"){
                const exact=lookup(h.rows);
                if(!exact||!b.connected||a.connected||req.password!=="fixture-correct"){h.check(false,"exact inactive credential update while incumbent remains");return;}
                h.credentialUpdates++;const updated=Object.assign({},exact,{version:String(Number(exact.version)+1)});h.rows=[updated];
                done({ok:true,profile:updated});return;
            }
            if(req.action==="activate"&&req.device===h.devicePath){
                const exact=lookup(h.rows);if(!exact||exact.active){h.check(false,"activate only exact restored UUID/version");return;}
                h.activations=h.activations.concat([req.id]);const active=Object.assign({},exact,{active:true});h.rows=h.rows.map(r=>r.id===active.id?active:r);
                a.connected=true;a.known=true;b.connected=false;done({ok:true,profile:active,notice:"CONNECTED // EXACT PROFILE READBACK"});return;
            }
            h.check(false,"unexpected mutation");
        }
    }
    Modules.NetworkWifiActions{id:owner;backend:backend;device:device;networks:source.wifiObservedNetworks;requireProfileAdmission:true;admissionTransport:transport;onProfileRestored:(previous,profile)=>h.restoreReceipts++;contextActive:window.menuOpen&&window.selectedMode==="wifi"}
    QtObject{id:source;property var wifiActions:owner;property var wifiObservedDevice:device;property var wifiObservedNetworks:[a,b];property bool wifiObservedEnabled:true;property var wifiObservedActive:a.connected?a:b.connected?b:null;property real observedWifiLinkMbps:144;property var wiredObservedDevices:[];property bool ethernetSampleKnown:true;property bool ethernetObservedConnected:false;property string ethernetObservedName:"";property real ethernetObservedMbps:-1;function requestWifiNetwork(n){return owner.request(n)}}
    NetworkW{id:window;screen:Quickshell.screens[0];networkSource:source;menuOpen:true}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const x of i.children??[]){const v=find(x,n);if(v)return v;}return null}
    function get(n){return find(window.contentItem,n)}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function check(ok,msg){if(!ok){console.error("NETWORK_TRASH_RECONNECT_FAIL",stage,msg);Qt.exit(1)}return ok}
    function reveal(i){const list=get("networkDeviceList");if(!i||!list)return false;const pt=i.mapToItem(list.contentItem,0,0);list.contentY=Math.max(list.originY,Math.min(list.originY+Math.max(0,list.contentHeight-list.height),pt.y-list.height/2));return true}
    Timer{interval:200;repeat:true;running:true;onTriggered:{
        if(++h.ticks>150){h.check(false,"timeout");return}
        const action=get("networkDeviceAction_0"),other=get("networkDeviceAction_1"),scan=get("networkWifiScan");
        if(h.stage===0){if(!action||!scan)return;h.putTrash(1);a.security=NM.WifiSecurityType.Sae;if(!h.check(h.click(scan)&&device.scannerEnabled&&h.plans===0&&h.restores===0,"scan never restores or activates"))return;h.stage++;return;}
        if(h.stage===1){if(!h.check(device.scannerEnabled&&h.click(action),"explicit Connect for trashed observed network"))return;h.stage++;return;}
        if(h.stage===2){if(!h.pendingRestore)return;if(!h.check(owner.phase==="admission-restore"&&h.restores===1&&h.activations.length===0&&h.nativeA===0&&!a.connected,"no premature native or exact activation before receipt"))return;h.click(action);h.click(action);if(!h.check(h.plans===1&&h.restores===1&&device.scannerEnabled,"scanner active and repeated Connect cannot duplicate restore"))return;h.doneRestore();h.stage++;return;}
        if(h.stage===3){if(owner.busy)return;if(!h.check(h.activations.length===1&&h.activations[0]===h.idA&&a.connected&&h.nativeA===0&&h.trashed.length===0,"verified restore triggers one exact activation"))return;h.putTrash(3);h.stage++;return;}
        if(h.stage===4){if(!h.check(h.click(action),"second deliberate connect"))return;h.stage++;return;}
        if(h.stage===5){if(!h.pendingRestore)return;h.reveal(other);if(!h.check(h.click(other)&&owner.queuedTarget===b,"new observed target supersedes in-flight restore"))return;h.doneRestore();h.stage++;return;}
        if(h.stage===6){if(owner.busy)return;if(!h.check(h.activations.length===1&&h.nativeB===1&&b.connected&&!a.connected&&h.rows[0].id===h.idA&&h.trashed.length===0,"restored older profile retained but obsolete intent never activated"))return;b.connected=false;h.putTrash(5);h.stage++;return;}
        if(h.stage===7){h.reveal(action);if(!h.check(h.click(action),"explicit failed restore request"))return;h.stage++;return;}
        if(h.stage===8){if(!h.pendingRestore)return;h.doneRestore(false);h.stage++;return;}
        if(h.stage===9){if(owner.busy)return;if(!h.check(h.activations.length===1&&h.nativeA===0&&h.restores===3&&owner.status.includes("RESTORE FAILED")&&h.trashed.length===1,"failed restore never connects or retries"))return;h.trashed=h.trashed.concat([h.row(h.idA2,9)]);h.reveal(action);h.stage++;return;}
        if(h.stage===10){if(!h.check(h.click(action),"ambiguous matching profile explicit request"))return;h.stage++;return;}
        if(h.stage===11){const choice=get("networkAdmissionChoice_1");if(!choice)return;if(!h.check(owner.phase==="admission-choice"&&owner.admissionChoices.length===2&&h.restores===3&&h.activations.length===1,"duplicates require selection; no guessed restore"))return;h.reveal(choice);h.stage++;return;}
        if(h.stage===12){if(!h.check(h.click(get("networkAdmissionChoice_1")),"choose exact second saved UUID"))return;h.stage++;return;}
        if(h.stage===13){if(!h.pendingRestore)return;if(!h.check(h.pendingRestore.row.id===h.idA2,"selected second UUID exact"))return;h.doneRestore();h.stage++;return;}
        if(h.stage===14){if(owner.busy)return;if(!h.check(h.activations.length===2&&h.activations[1]===h.idA2&&h.trashed.length===1&&h.trashed[0].id===h.idA&&h.nativeA===0,"second exact saved profile only"))return;h.putTrash(11);h.reveal(action);h.stage++;return;}
        if(h.stage===15){if(!h.check(h.click(action),"final connect intent"))return;h.stage++;return;}
        if(h.stage===16){if(!h.pendingRestore)return;window.menuOpen=false;h.doneRestore();h.stage++;return;}
        if(h.stage===17){if(owner.busy)return;if(!h.check(h.activations.length===2&&h.nativeA===0&&!a.connected&&h.rows[0].id===h.idA&&h.restoreReceipts===4,"closing menu cancels connection but exact completed restoration remains"))return;window.menuOpen=true;b.connected=true;h.putTrash(14);h.stage++;return;}
        if(h.stage===18){if(!action)return;h.reveal(action);if(!h.check(h.click(action),"Connect with incumbent active"))return;h.stage++;return;}
        if(h.stage===19){if(!h.pendingRestore)return;h.doneRestore();h.stage++;return;}
        if(h.stage===20){const field=get("networkWifiPassword"),saved=get("networkWifiUseSavedCredentials");if(!field||!saved)return;if(!h.check(owner.needsPassword&&b.connected&&!a.connected&&h.activations.length===2&&h.credentialUpdates===0,"restored exact profile does not activate before credential decision"))return;const cancel=get("networkWifiPasswordCancel");h.reveal(cancel);h.stage++;return;}
        if(h.stage===21){const cancel=get("networkWifiPasswordCancel");if(!h.check(cancel&&h.click(cancel)&&b.connected&&!a.connected&&!owner.needsPassword&&h.activations.length===2,"cancel retains prior link and restored profile"))return;h.stage++;return;}
        if(h.stage===22){if(!action)return;h.reveal(action);if(!h.check(h.click(action),"exact restored saved profile preflight again"))return;h.stage++;return;}
        if(h.stage===23){const field=get("networkWifiPassword"),join=get("networkWifiPasswordJoin");if(!field||!join)return;if(!h.check(b.connected&&owner.canEnterPassword&&owner.validPassword("fixture-correct")&&!owner.validPassword("bad"),"actual WPA2 profile password validation despite SAE AP"))return;field.forceActiveFocus();field.insert(0,"fixture-correct");h.reveal(join);h.stage++;return;}
        if(h.stage===24){const join=get("networkWifiPasswordJoin");if(!h.check(join&&h.click(join),"explicit typed credential submit"))return;h.stage++;return;}
        if(h.stage===25){if(owner.busy)return;if(!h.check(h.credentialUpdates===1&&h.activations.length===3&&h.activations[2]===h.idA&&a.connected&&!b.connected&&h.nativeA===0,"one exact credential update then explicit activation"))return;console.info("NETWORK_TRASH_RECONNECT_PASS");Qt.quit();}
    }}
}
