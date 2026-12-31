import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"
import "modules" as Modules
import "components" as Components

ShellRoot{
    id:h
    property int step:0
    property int ticks:0
    property bool waiting:false
    property real phaseWitness:-1
    property int extraReads:0
    readonly property var virtualModes:["bond","bridge","ip-tunnel","macsec","team","vlan","wireguard"]
    property int virtualIndex:0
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
    PanelWindow{
        screen:Quickshell.screens[0];anchors{top:true;right:true}
        implicitWidth:100;implicitHeight:70
        Modules.Bluetooth{id:bluetoothDock}
    }
    QtObject{id:inventory
        function submit(req,done){
            if(req.action!=="read-type"){done({ok:false,notice:"unexpected request"});return;}
            h.extraReads++;
            const devices=req.type==="infiniband"?[{path:"/fixture/ib",name:"fixture-ib",managed:true,activated:false}]:req.type==="mobile"?[{path:"/fixture/md",name:"fixture-modem",managed:true,activated:true}]:h.virtualModes.includes(req.type)?[{path:"/fixture/"+req.type,name:"fixture-"+req.type,managed:true,activated:false}]:[];
            const saved=req.type==="dsl"?[{id:"fixture-dsl",name:"Saved PPPoE",nativeType:"pppoe",active:false}]:h.virtualModes.includes(req.type)?[{id:"fixture-"+req.type,name:"Saved "+req.type,nativeType:req.type,active:false}]:[];
            done({ok:true,type:req.type,devices:devices,savedProfiles:saved});
        }
    }
    NetworkW{id:window;screen:Quickshell.screens[0];networkSource:source;bluetoothSource:blue;profileTransport:inventory}
    // Also qualify the exact production source binding without interacting
    // with native networks, Bluetooth hardware, or the external editor.
    NetworkW{id:production;screen:Quickshell.screens[0];networkSource:dock}
    function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const r=find(c,n);if(r)return r;}return null;}
    function get(n){return find(window.contentItem,n);}
    function check(ok,why){if(!ok){console.error("NETWORK_UNIFIED_FAIL",step,why);waiting=true;Qt.callLater(()=>Qt.exit(1));}return ok;}
    function capture(name,next){waiting=true;if(!h.get("networkWindowFrame").grabToImage(img=>{img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png");waiting=false;step=next;}))h.check(false,"native frame capture");}
    function railY(i){return i.mapToItem(get("networkModeRailView").contentItem,0,0).y;}
    function click(i){if(i?.objectName?.startsWith("networkMode_"))get("networkModeRailView").reveal(i);return !!i&&i.visible&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    Timer{interval:350;repeat:true;running:true;onTriggered:{
        if(h.waiting)return;if(++h.ticks>55){h.check(false,"timeout "+JSON.stringify([window.selectedMode,window.extraType,h.extraReads,window.extraReceipt,window.extraNotice]));return;}
        if(h.step===0){
            const dockArt=h.find(bluetoothDock,"bluetoothDockEngraving");
            if(!h.check(dockArt&&bluetoothDock.contentGlowSource===dockArt&&h.find(dockArt,"networkBluetoothRune").visible&&!dockArt.hotspot&&Qt.colorEqual(dockArt.innerWaveInk,Components.Colors.white)&&Qt.colorEqual(dockArt.coreInk,Components.Colors.blue),"actual Bluetooth dock shared rune and sampled engraving"))return;
            bluetoothDock.grabToImage(img=>img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/bluetooth-dock-rune.png"));
            if(!h.check(!window.menuOpen&&dock.networkPollPaused&&h.click(dock)&&window.menuOpen&&window.selectedMode==="wifi"&&h.managerCalls===0,"actual dock left opens Wi-Fi and never launches editor"))return;h.step++;return;}
        if(h.step===1){
            const b=h.get("networkMode_bluetooth"),f=h.get("networkMode_wifi"),e=h.get("networkMode_ethernet"),a=h.get("networkDeviceAction_0"),u=h.get("networkDeviceAction_1");
            if(!h.check(b&&f&&e&&a&&u&&h.railY(b)<h.railY(f)&&h.railY(f)<h.railY(e)&&f.selected&&a.interactive&&!u.interactive&&h.get("networkWindowFrame").managed,"ordered real vertical modes, saved network action and unsaved refusal"))return;
            const bluetooth=h.get("networkTypeGlyph_bluetooth"),wifi=h.get("networkTypeGlyph_wifi"),eth=h.get("networkTypeGlyph_ethernet");
            if(!h.check(bluetooth?.item&&wifi?.item&&eth?.item&&!bluetooth.item.hotspot&&h.find(bluetooth.item,"networkBluetoothRune").visible&&Qt.colorEqual(bluetooth.item.innerWaveInk,Components.Colors.white)&&Qt.colorEqual(bluetooth.item.coreInk,Components.Colors.blue)&&wifi.item.whiteWaves&&h.find(wifi.item,"networkWaveGlyph").color===Components.Colors.white&&wifi.item.stateName==="medium"&&wifi.item.marks.length===5&&Qt.colorEqual(wifi.item.satelliteInk,Components.Colors.magenta)&&eth.item.linkAnimating,"canonical Bluetooth, selected magenta medium satellite, running Ethernet artwork"))return;
            for(const id of ["bluetooth","wifi","hotspot","ethernet"]){const glyph=h.get("networkTypeGlyph_"+id),hash=h.get("networkTypeGlyphHash_"+id),button=h.get("networkMode_"+id);if(!h.check(hash&&hash.safeSource===(id==="ethernet"?glyph:h.get("networkTypeGlyphMask_"+id))&&hash.parent===glyph.parent&&hash.z<glyph.z&&hash.width===glyph.width&&hash.height===glyph.height&&button.primaryGlowSource===null&&!button.primaryGlowEnabled,"one live glyph and colocated pure blur "+id))return;}
            for(const id of ["bluetooth","wifi","hotspot","ethernet"]){const label=h.get("networkTypeLabel_"+id),glyph=h.get("networkTypeGlyph_"+id),button=h.get("networkMode_"+id);const gp=glyph.mapToItem(button,0,0),lp=label?.mapToItem(button,0,0),hash=h.get("networkTypeLabelHash_"+id);if(!h.check(label&&Qt.colorEqual(label.color,Components.Colors.white)&&gp.y+glyph.height<=lp.y+.1&&lp.y+label.height<=button.height+.1&&label.implicitWidth<=button.width&&hash?.glyph===label&&hash.ink===button.primaryGlowColor&&hash.maskItem.visible===false&&hash.parent===label.parent&&hash.z<label.z&&hash.width===label.width&&hash.height===label.height&&button.labelGlowSource===null&&!button.labelGlowEnabled,"white single-source label with contained glyph "+id))return;}
            for(const id of ["bluetooth","hotspot"]){const b=h.get("networkMode_"+id),mask=h.get("networkTypeGlyphMask_"+id),hash=h.get("networkTypeLabelHash_"+id);if(!h.check(b.idlePrimaryColor===Components.Colors.blue&&hash.ink===Components.Colors.blue&&mask.visible===false&&mask.item.coreInk===Components.Colors.blue&&mask.item.innerWaveInk===Components.Colors.blue,"radio retained white face, exact hidden blue mask "+id))return;}
            const hotspot=h.get("networkTypeGlyph_hotspot");if(!h.check(hotspot?.item?.hotspot&&hotspot.item.text.includes("✟")&&!h.find(hotspot.item,"networkBluetoothRune").visible&&Qt.colorEqual(hotspot.item.innerWaveInk,Components.Colors.white)&&Qt.colorEqual(hotspot.item.coreInk,Components.Colors.blue),"Hotspot retains original cross, both inner waves white"))return;
            const heading=h.get("networkModeHeading");
            if(!h.check(heading&&heading.text==="WI-FI"&&heading.face.documentSelectionValue==="WI-FI"&&heading.runs(false).includes("WI-FI")&&heading.runs(true).includes("WI-FI"),"inline Wi-Fi white hyphen and cyan-only hash"))return;
            h.phaseWitness=eth.item.phase;
            if(!h.check(h.click(u)&&h.wifiCalls===0&&h.click(a)&&h.wifiCalls===1&&saved.connected,"explicit saved network action only mock owner"))return;
            if(!h.check(!h.get("networkManageConnections")&&h.managerCalls===0,"standalone advanced connection button removed"))return;h.capture("network-wifi",2);return;}
        if(h.step===2){
            if(!h.check(h.get("networkTypeGlyph_ethernet").item.phase!==h.phaseWitness,"Ethernet real visual phase advances while rail visible"))return;
            if(!h.check(h.get("networkDeviceAction_0").labelText==="DISCONNECT"&&h.click(h.get("networkDeviceAction_0"))&&h.wifiCalls===2&&!saved.connected&&h.click(h.get("networkMode_bluetooth")),"Wi-Fi disconnect and Bluetooth mode pointer"))return;h.step++;return;}
        if(h.step===3){
            const a=h.get("networkDeviceAction_0"),u=h.get("networkDeviceAction_1");
            if(!h.check(window.selectedMode==="bluetooth"&&h.get("networkMode_bluetooth").selected&&Qt.colorEqual(h.get("networkTypeGlyph_bluetooth").item.coreInk,Components.Colors.magenta)&&Qt.colorEqual(h.get("networkTypeGlyph_bluetooth").item.color,Components.Colors.magenta)&&Qt.colorEqual(h.get("networkTypeLabel_bluetooth").color,Components.Colors.white)&&a.interactive&&!u.interactive&&!h.get("networkManageConnections")&&h.btConnectCalls===0,"Bluetooth observed pair only; mode switch has no side effects"))return;
            if(!h.check(h.click(a)&&h.btConnectCalls===1&&paired.connected,"explicit paired device connect synthetic only"))return;h.capture("network-bluetooth",4);return;}
        if(h.step===4){
            if(!h.check(h.click(h.get("networkDeviceAction_0"))&&h.btDisconnectCalls===1&&!paired.connected&&h.click(h.get("networkMode_ethernet")),"paired disconnect and Ethernet mode"))return;h.step++;return;}
        if(h.step===5){
            if(!h.check(window.selectedMode==="ethernet"&&Qt.colorEqual(h.get("networkTypeGlyph_ethernet").item.ink,Components.Colors.magenta)&&Qt.colorEqual(h.get("networkTypeLabel_ethernet").color,Components.Colors.white)&&h.get("networkModeStatus").text==="fictional-wired // LINK UP"&&h.get("networkDeviceList").count===1&&!h.get("networkDeviceAction_0").visible,"Ethernet real observed information without invented action"))return;
            source.ethernetSampleKnown=false;h.step++;return;}
        if(h.step===6){
            if(!h.check(h.get("networkModeStatus").text==="WIRED LINK SAMPLE UNAVAILABLE"&&!h.get("networkManageConnections")&&h.managerCalls===0,"unknown wired observation without redundant editor button"))return;
            h.waiting=true;if(!h.get("networkWindowFrame").grabToImage(img=>{img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/network-unified.png");h.waiting=false;h.step++;}))h.check(false,"native frame capture");return;}
        if(h.step===7){
            if(!h.check(h.click(h.get("managedHeaderClose"))&&!window.menuOpen,"standard actual PA header close"))return;
            pointer.mouseClick(dock,dock.width/2,dock.height/2,Qt.RightButton,Qt.NoModifier,0);
            if(!h.check(h.click(dock)&&window.menuOpen&&window.selectedMode==="ethernet"&&h.managerCalls===0,"existing right-click dock toggles and opens Ethernet; no external launch"))return;
            h.step=8;return;}
        if(h.step===8){
            const names=["bluetooth","wifi","ethernet","infiniband","mobile","dsl"].concat(h.virtualModes),buttons=names.map(id=>h.get("networkMode_"+id));
            if(!h.check(buttons.every((b,i)=>b&&b.visible&&(i===0||h.railY(b)>h.railY(buttons[i-1])))&&buttons[4].labelText==="Mobile Bb"&&buttons[5].labelText==="DSL // PPPoE"&&h.click(buttons[3]),"six ordered selectors and actual InfiniBand pointer"))return;
            h.step=9;return;
        }
        if(h.step===9){
            const d=h.get("networkExtraDevice_0");if(!d)return;
            if(!h.check(window.selectedMode==="infiniband"&&d.text==="fixture-ib // OBSERVED"&&h.get("networkSavedProfiles").visible&&h.extraReads===1&&h.click(h.get("networkMode_mobile")),"exact InfiniBand observation, saved profile gear available"))return;
            h.step=10;return;
        }
        if(h.step===10){
            const d=h.get("networkExtraDevice_0");if(!d||d.text!=="fixture-modem // ACTIVATED")return;
            if(!h.check(window.selectedMode==="mobile"&&h.get("networkSavedProfiles").visible&&h.extraReads===2&&h.click(h.get("networkMode_dsl")),"actual modem receipt, DSL pointer"))return;
            h.step=11;return;
        }
        if(h.step===11){
            const p=h.get("networkExtraProfile_0");if(!p)return;
            const refresh=h.get("networkExtraRefresh");if(!h.check(refresh?.label==="REFRESH"&&Qt.colorEqual(refresh.accentColor,Components.Colors.yellow)&&Qt.colorEqual(refresh.idleForegroundColor,Components.Colors.yellow)&&Qt.colorEqual(refresh.idleBorderColor,Components.Colors.yellow)&&Qt.colorEqual(refresh.idleContentGlowColor,Components.Colors.yellow),"actual Network inventory refresh yellow semantics"))return;
            if(!h.check(window.selectedMode==="dsl"&&p.text==="Saved PPPoE // PPPOE // SAVED"&&h.get("networkModeStatus").text==="0 DEVICE(S) // 1 SAVED PROFILE(S)"&&h.extraReads===3&&h.click(h.get("networkExtraRefresh")),"real saved profile and no fabricated DSL hardware, explicit refresh"))return;
            h.capture("network-dsl",12);return;
        }
        if(h.step===12){
            if(!h.check(h.extraReads===4&&h.click(h.get("networkMode_wifi"))&&window.selectedMode==="wifi"&&!h.get("networkExtraTypeInventory").visible&&h.wifiCalls===2&&h.btConnectCalls===1&&h.btDisconnectCalls===1,"return legacy WiFi with no new connection actions"))return;
            h.step=13;return;}
        if(h.step===13){
            const view=h.get("networkModeRailView"),last=h.get("networkMode_wireguard"),bar=h.get("networkModeRailScrollbar");
            if(!h.check(view&&last&&bar&&last.height===36&&view.contentHeight>=h.railY(last)+last.height&&bar.visible===(view.contentHeight>view.height),"actual fixed-height rail content and conditional reserved scrollbar"))return;
            if(bar.visible){const first=h.get("networkMode_bluetooth");view.reveal(first);h.phaseWitness=view.contentY;pointer.mouseWheel(first,first.width/2,first.height/2,Qt.NoButton,Qt.NoModifier,0,-120,0);}
            h.step=14;return;
        }
        if(h.step===14){
            const view=h.get("networkModeRailView"),bar=h.get("networkModeRailScrollbar");
            if(!h.check(!bar.visible||(view.contentY>h.phaseWitness&&view.width+bar.reservedExtent<=bar.geometryHost.width+.5),"actual wheel over row scrolls in reserved gutter"))return;
            h.step=15;return;
        }
        if(h.step===15){
            const view=h.get("networkModeRailView"),button=h.get("networkMode_"+h.virtualModes[h.virtualIndex]);
            if(!h.check(button&&button.height===36&&h.get("networkTypeLabel_"+h.virtualModes[h.virtualIndex]).implicitWidth<=button.width-2,"virtual mode actual button and full caption"))return;
            if(h.railY(button)<view.contentY||h.railY(button)+button.height>view.contentY+view.height)button.forceActiveFocus();
            if(!h.check(h.railY(button)>=view.contentY-.5&&h.railY(button)+button.height<=view.contentY+view.height+.5&&h.click(button),"keyboard reveal and actual pointer "+h.virtualModes[h.virtualIndex]))return;
            h.step=16;return;
        }
        if(h.step===16){
            const k=h.virtualModes[h.virtualIndex],d=h.get("networkExtraDevice_0"),p=h.get("networkExtraProfile_0");
            if(window.selectedMode!==k||d?.text!=="fixture-"+k+" // OBSERVED"||p?.text!=="Saved "+k+" // "+k.toUpperCase()+" // SAVED")return;
            if(!h.check(h.extraReads===5+h.virtualIndex&&h.get("networkSavedProfiles").visible===["bond","bridge","ip-tunnel","vlan","macsec","team","wireguard"].includes(k),"exact passive virtual inventory "+k))return;
            if(++h.virtualIndex<h.virtualModes.length){h.step=15;return;}
            h.capture("network-wireguard",17);return;
        }
        if(h.step===17){if(!h.check(h.extraReads===11&&h.wifiCalls===2&&h.btConnectCalls===1&&h.btDisconnectCalls===1,"no new connection effects"))return;console.info("NETWORK_UNIFIED_PASS");Qt.quit();}
    }}
}
