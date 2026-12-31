import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import Quickshell.Networking as NM
import "widgets"
import "modules" as Modules
ShellRoot {
    id:h
    property int step:0
    property int ticks:0
    property bool waiting:false
    property int radioWrites:0
    property int scanWrites:0
    property double scanStarted:0
    property int openCalls:0
    property int secureCalls:0
    property int pskCalls:0
    property int savedCalls:0
    property int managerCalls:0
    property int invalidCalls:0
    property int slowCalls:0
    property int secondCalls:0
    property bool correctPskWitness:false
    property bool quarantineOpen:false
    property bool quarantineSecure:false
    property int admissionChecks:0
    QtObject {
        id:backend
        property bool wifiEnabled:true
        property bool wifiHardwareEnabled:true
        onWifiEnabledChanged:h.radioWrites++
    }
    QtObject {
        id:device
        property string name:"fictional-wifi"
        property bool scannerEnabled:false
        onScannerEnabledChanged:h.scanWrites++
    }
    component FakeNetwork:QtObject {
        required property string name
        property var device:h.dev
        property int security:NM.WifiSecurityType.Open
        property bool known:false
        property bool connected:false
        property bool stateChanging:false
        signal connectionFailed(int reason)
        function disconnect(){connected=false;}
        function connect(){h.invalidCalls++}
        function connectWithPsk(value){h.invalidCalls++}
    }
    readonly property var dev:device
    FakeNetwork{
        id:open;name:"Fictional open"
        function connect(){h.openCalls++;stateChanging=true;Qt.callLater(function(){known=true;connected=true;stateChanging=false;});}
    }
    FakeNetwork{
        id:secure;name:"Fictional WPA2";security:NM.WifiSecurityType.Wpa2Psk
        function connect(){h.secureCalls++;stateChanging=true;Qt.callLater(function(){stateChanging=false;connectionFailed(NM.ConnectionFailReason.NoSecrets);});}
        function connectWithPsk(value){
            // Synthetic placeholder witness only; no secret stored or printed.
            h.pskCalls++;h.correctPskWitness=value==="fixture-correct";
            stateChanging=true;Qt.callLater(function(){
                stateChanging=false;
                if(h.correctPskWitness){known=true;connected=true;}
                else connectionFailed(NM.ConnectionFailReason.NoSecrets);
            });
        }
    }
    FakeNetwork{
        id:saved;name:"Fictional saved missing key";security:NM.WifiSecurityType.Sae;known:true
        function connect(){h.savedCalls++;Qt.callLater(function(){connectionFailed(NM.ConnectionFailReason.NoSecrets);});}
    }
    FakeNetwork{id:enterprise;name:"Fictional <b>enterprise</b>\u202e";security:NM.WifiSecurityType.Wpa2Eap}
    FakeNetwork{id:slow;name:"Fictional band A";known:true;function connect(){h.slowCalls++;stateChanging=true}}
    FakeNetwork{id:second;name:"Fictional band B";known:true;function connect(){h.secondCalls++;stateChanging=true}}
    Modules.NetworkWifiActions{
        id:owner
        backend:backend;device:device;networks:source.wifiObservedNetworks
        requireProfileAdmission:true
        admissionTransport:QtObject{function submit(request,callback){
            h.admissionChecks++;
            if(Object.keys(request).length!==5||request.action!=="plan-wifi-connect"){h.check(false,"admission contains unexpected data");return;}
            const held=(h.quarantineOpen&&request.ssid===open.name)||(h.quarantineSecure&&request.ssid===secure.name);
            callback(held?{ok:false,notice:"MATCHING PROFILE IN TRASH // RESTORE FIRST"}:{ok:true,route:"native"});
        }}
        contextActive:window.menuOpen&&window.selectedMode==="wifi"
    }
    QtObject{
        id:source
        property var wifiActions:owner
        property var wifiObservedDevice:device
        property var wifiObservedNetworks:[open,secure,saved,enterprise]
        property var wifiObservedActive:open.connected?open:secure.connected?secure:null
        property bool wifiObservedEnabled:backend.wifiEnabled
        property real observedWifiLinkMbps:144
        property var wiredObservedDevices:[]
        property bool ethernetSampleKnown:true
        property string ethernetObservedName:""
        property bool ethernetObservedConnected:false
        property real ethernetObservedMbps:-1
        property bool connectionEditorPending:false
        property string connectionEditorNotice:""
        signal connectionEditorFinished(int epoch,string notice)
        function requestConnectionManager(){h.managerCalls++;return true}
        function requestWifiNetwork(network){return owner.request(network)}
    }
    PanelWindow{
        screen:Quickshell.screens[0];anchors{top:true;left:true} implicitWidth:250;implicitHeight:70
        Modules.Network{id:dock;networkWindow:window}
    }
    NetworkW{id:window;screen:Quickshell.screens[0];networkSource:source}
    Item{parent:window.contentItem;visible:false;TestEvent{id:pointer}}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children||[]){const r=find(c,n);if(r)return r;}return null;}
    function get(n){return find(window.contentItem,n);}
    function click(i){return !!i&&i.visible&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    function check(ok,why){if(!ok){console.error("NETWORK_WIFI_NATIVE_FAIL",step,why);waiting=true;Qt.callLater(()=>Qt.exit(1));}return ok;}
    function enter(field,value){field.forceActiveFocus();field.clear();field.insert(0,value);}
    function capture(name,next){waiting=true;get("networkWindowFrame").grabToImage(img=>{img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png");waiting=false;step=next;});}
    Timer{interval:180;repeat:true;running:true;onTriggered:{
        if(h.waiting)return;if(++h.ticks>210){h.check(false,"timeout");return;}
        if(h.step===0){if(!h.check(!window.menuOpen&&h.radioWrites===0&&h.scanWrites===0&&h.click(dock)&&window.menuOpen,"actual Wi-Fi launcher, no implicit scan or radio"))return;h.step++;return;}
        if(h.step===1){if(!h.check(h.scanWrites===0&&!device.scannerEnabled&&h.click(h.get("networkWifiScan"))&&device.scannerEnabled&&owner.scanConfirmed&&h.scanWrites===1,"explicit native scan request"))return;
            h.scanStarted=Date.now();h.step=100;return;}
        if(h.step===100){
            if(Date.now()-h.scanStarted<13000)return;
            if(!h.check(owner.scanActive&&device.scannerEnabled&&h.scanWrites===1&&h.get("networkWifiScan").labelText==="STOP SCAN","scan persists beyond old 12-second lease"))return;
            if(!h.check(h.click(h.get("networkWifiScan"))&&!owner.scanActive&&!device.scannerEnabled&&h.scanWrites===2&&owner.scanNotice.includes("OBSERVATIONS RETAINED"),"actual explicit Stop Scan"))return;
            if(!h.check(h.click(h.get("networkWifiScan"))&&device.scannerEnabled&&h.scanWrites===3,"second explicit scan starts"))return;
            if(!h.check(h.click(h.get("networkMode_ethernet"))&&!device.scannerEnabled&&h.scanWrites===4&&h.click(h.get("networkMode_wifi"))&&h.scanWrites===4,"mode departure tears down only owned scanner"))return;h.step=2;return;}
        if(h.step===2){device.scannerEnabled=true;const before=h.scanWrites;
            if(!h.check(h.click(h.get("networkWifiScan"))&&owner.scanActive&&!owner.scanOwned&&h.click(h.get("networkWifiScan"))&&!owner.scanActive&&device.scannerEnabled&&h.scanWrites===before&&h.click(h.get("networkWifiScan"))&&h.click(h.get("networkMode_ethernet"))&&device.scannerEnabled&&h.scanWrites===before,"preexisting scanner never owned or stopped"))return;
            device.scannerEnabled=false;if(!h.click(h.get("networkMode_wifi")))return;h.step++;return;}
        if(h.step===3){backend.wifiHardwareEnabled=false;
            if(!h.check(!h.get("networkWifiRadio").available&&h.click(h.get("networkWifiRadio"))&&backend.wifiEnabled&&h.radioWrites===0,"hardware block refuses radio mutation"))return;
            backend.wifiHardwareEnabled=true;
            if(!h.check(h.get("networkWifiRadio").redActionFace&&h.get("networkWifiPowerGlyph").font.pixelSize===20&&String(h.get("networkWifiRadio").idleForegroundColor)==="#dcf3fa"&&String(h.get("networkWifiRadio").hoverFillColor)==="#f2be4e"&&String(h.get("networkWifiRadio").hoverForegroundColor)==="#dcf3fa"&&String(h.get("networkWifiRadio").hoverBorderColor)==="#d16041"&&h.click(h.get("networkWifiRadio"))&&!backend.wifiEnabled&&h.radioWrites===1&&owner.radioNotice.includes("READBACK"),"actual scoped radio off + readback"))return;
            if(!h.check(h.click(h.get("networkWifiRadio"))&&backend.wifiEnabled&&h.radioWrites===2,"actual radio on + readback"))return;h.step++;return;}
        if(h.step===4){const advanced=h.get("networkDeviceAction_3");
            if(!h.check(advanced&&advanced.interactive&&h.get("networkDeviceName_3").textFormat===Text.PlainText&&h.get("networkDeviceName_3").text==="Fictional <b>enterprise</b>\ufffd"&&h.click(advanced)&&h.invalidCalls===0&&owner.status.includes("EDITOR"),"unsaved enterprise checks saved profile then remains editor-only"))return;
            h.quarantineOpen=true;
            if(!h.check(h.click(h.get("networkDeviceAction_0"))&&h.openCalls===0&&owner.status.includes("IN TRASH"),"generic nearby connection cannot activate quarantined profile"))return;
            h.quarantineOpen=false;
            if(!h.check(h.click(h.get("networkDeviceAction_0"))&&h.openCalls===1,"explicit open network connect"))return;h.step++;return;}
        if(h.step===5){if(!open.connected)return;
            if(!h.check(owner.status.includes("CONNECTED")&&open.known&&h.click(h.get("networkDeviceAction_0"))&&!open.connected,"connected saved observed then disconnect pointer"))return;
            if(!h.check(h.click(h.get("networkDeviceAction_0"))&&h.openCalls===2,"reconnect incumbent for secured preflight"))return;h.step=50;return;}
        if(h.step===50){if(!open.connected)return;if(!h.check(h.click(h.get("networkDeviceAction_1"))&&h.secureCalls===0&&owner.needsPassword&&open.connected,"unknown secured preflight leaves incumbent connected"))return;h.step=6;return;}
        if(h.step===6){const field=h.get("networkWifiPassword"),join=h.get("networkWifiPasswordJoin");if(!field||!join)return;
            if(!h.check(h.get("networkDeviceList")&&h.get("networkDeviceAction_0")&&owner.needsPassword&&field.echoMode===TextInput.Password&&field.text===""&&!join.interactive,"real password field masked, empty, disabled submit"))return;
            if(!h.check(open.connected&&h.click(h.get("networkDeviceAction_1"))&&!owner.needsPassword&&open.connected&&h.pskCalls===0,"cancel inline preflight keeps incumbent link"))return;h.step=61;return;}
        if(h.step===61){if(!h.check(h.click(h.get("networkDeviceAction_1"))&&owner.needsPassword&&open.connected,"reopen inline preflight preserves incumbent"))return;h.step=62;return;}
        if(h.step===62){if(!h.get("networkWifiPassword"))return;h.capture("network-wifi-password-empty",60);return;}
        if(h.step===60){const field=h.get("networkWifiPassword"),join=h.get("networkWifiPasswordJoin");if(!field||!join)return;
            h.enter(field,"bad");if(!h.check(!join.interactive&&h.pskCalls===0,"invalid key refused without native dispatch"))return;
            h.quarantineSecure=true;h.enter(field,"fixture-wrong");
            if(!h.check(h.click(join)&&h.pskCalls===0&&owner.status.includes("IN TRASH"),"recheck Trash before any credential dispatch"))return;
            h.quarantineSecure=false;h.step=601;return;}
        if(h.step===601){if(!h.check(h.click(h.get("networkDeviceAction_1"))&&owner.needsPassword,"unquarantined secured entry can reopen"))return;h.step=602;return;}
        if(h.step===602){const field=h.get("networkWifiPassword"),join=h.get("networkWifiPasswordJoin");if(!field||!join)return;
            h.enter(field,"fixture-wrong");if(!h.check(h.click(join)&&h.pskCalls===1,"synthetic incorrect key dispatch direct to exact owner"))return;h.step=7;return;}
        if(h.step===7){const field=h.get("networkWifiPassword"),join=h.get("networkWifiPasswordJoin");if(!field||!join||!owner.needsPassword)return;
            if(!h.check(field.text===""&&!join.interactive&&h.pskCalls===1,"wrong credential cleared, no auto retry"))return;
            h.enter(field,"fixture-correct");if(!h.check(h.click(join)&&h.pskCalls===2&&h.correctPskWitness,"explicit corrected credential dispatch"))return;h.step++;return;}
        if(h.step===8){if(!secure.connected)return;if(!h.check(!h.get("networkWifiPassword")&&secure.known&&owner.status.includes("SAVED PROFILE"),"authoritative connection/profile readback clears secret UI"))return;
            if(!h.check(h.click(h.get("networkDeviceAction_2"))&&h.savedCalls===0&&owner.needsPassword&&secure.connected,"saved profile missing key preflight preserves active link"))return;h.step++;return;}
        if(h.step===9){const field=h.get("networkWifiPassword");if(!field)return;h.enter(field,"synthetic-only");
            const cancel=h.get("networkWifiPasswordCancel"),list=h.get("networkDeviceList"),pos=cancel?.mapToItem(list,0,0);if(!h.check(cancel.redActionFace&&!cancel.destructive&&String(cancel.hoverForegroundColor)==="#dcf3fa"&&String(cancel.hoverBorderColor)==="#d16041"&&pos&&pos.y>=0&&pos.y+cancel.height<=list.height&&h.click(cancel)&&!owner.needsPassword&&h.pskCalls===2,"fully reachable inline password Cancel clears without submission"))return;
            h.step=90;return;}
        if(h.step===90){if(h.get("networkWifiPassword"))return;
            if(!h.check(h.click(h.get("networkDeviceAction_2"))&&h.savedCalls===0&&owner.needsPassword&&secure.connected,"new saved-profile preflight after cancel"))return;h.step=91;return;}
        if(h.step===91){const field=h.get("networkWifiPassword");if(!field)return;h.enter(field,"synthetic-only");
            if(!h.check(h.get("networkWifiUseSavedCredentials")&&h.click(h.get("networkWifiUseSavedCredentials"))&&h.savedCalls===1,"only explicit saved credential choice starts association"))return;h.step=92;return;}
        if(h.step===92){if(!owner.needsPassword)return;source.wifiObservedNetworks=[open,secure,enterprise];
            if(!h.check(!owner.needsPassword&&!owner.submitPassword("synthetic-only")&&h.invalidCalls===0,"removed stale exact network cannot dispatch credential"))return;
            h.step=10;return;}
        if(h.step===10){if(!h.check(!h.get("networkWifiPassword")&&h.pskCalls===2&&h.managerCalls===0,"stale prompt retired, no credential replay"))return;
            source.wifiObservedNetworks=[slow,second];h.step=120;return;}
        if(h.step===120){h.get("networkDeviceList").positionViewAtBeginning();h.step=12;return;}
        if(h.step===12){
            const a=h.get("networkDeviceAction_0"),b=h.get("networkDeviceAction_1");
            if(!a||!b)return;
            // Locate actual current rows by displayed name (older retained observations remain below).
            const findAction=name=>{for(let i=0;i<8;i++){const n=h.get("networkDeviceName_"+i);if(n?.text===name)return h.get("networkDeviceAction_"+i);}return null;};
            const one=findAction("Fictional band A"),two=findAction("Fictional band B");
            if(!one||!two){h.get("networkDeviceList").positionViewAtEnd();return;}
            if(!h.check(h.click(one)&&h.slowCalls===1&&owner.pendingTarget===slow&&two.interactive&&h.click(two)&&h.secondCalls===1&&owner.pendingTarget===second,"actual latest intent switch while prior native activation pending"))return;
            slow.stateChanging=false;slow.connectionFailed(NM.ConnectionFailReason.NoSecrets);
            if(!h.check(owner.pendingTarget===second&&!owner.needsPassword,"stale previous failure ignored"))return;
            second.connected=true;second.stateChanging=false;h.step=13;return;}
        if(h.step===13){if(!h.check(owner.phase==="idle"&&owner.status.includes("CONNECTED")&&h.slowCalls===1&&h.secondCalls===1,"latest activation settled without retry"))return;h.capture("network-wifi-native",11);return;}
        if(h.step===11){if(!h.check(h.click(h.get("networkWifiScan"))&&owner.scanActive&&h.click(h.get("managedHeaderClose"))&&!window.menuOpen&&!device.scannerEnabled&&h.pskCalls===2,"actual close no implicit actions"))return;
            console.info("NETWORK_WIFI_NATIVE_PASS");Qt.quit();}
    }}
}
