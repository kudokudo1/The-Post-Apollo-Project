import QtQuick
import QtTest
import Quickshell
import Quickshell.Networking as NM
import qs.components as Components
import "widgets"
import "modules" as Modules
ShellRoot{
    id:h
    property int stage:0
    property int ticks:0
    property int connects:0
    property int disconnects:0
    property real firstPulse:1
    property real mediumWidth:0
    property bool capturing:false
    property var churnRow:null
    property int churnCount:0
    function capture(item,name,next){capturing=true;item.grabToImage(img=>{if(!img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png")){h.check(false,"actual satellite raster capture");return;}capturing=false;h.stage=next;});}
    TestEvent{id:pointer}
    QtObject{id:backend;property bool wifiEnabled:true;property bool wifiHardwareEnabled:true}
    QtObject{id:device;property string name:"fixturewifi";property bool scannerEnabled:false;onScannerEnabledChanged:source.wifiObservedNetworks=scannerEnabled?[a,b,c,d]:[a,b,c]}
    component N:QtObject{
        required property string name
        property var device:h.dev
        property bool known:true
        property bool connected:false
        property bool stateChanging:false
        property real signalStrength:.6
        property int security:NM.WifiSecurityType.Open
        signal connectionFailed(int reason)
        function connect(){h.connects++;stateChanging=true}
        function disconnect(){h.disconnects++;connected=false}
    }
    readonly property var dev:device
    N{id:a;name:"Fixture.medium//literal connected network name beyond row width"}
    N{id:b;name:"Fixture zero";signalStrength:0}
    N{id:c;name:"Fixture unknown";signalStrength:NaN}
    N{id:d;name:"Fixture last seen";signalStrength:.62;known:false}
    Modules.NetworkWifiActions{id:owner;backend:backend;device:device;networks:source.wifiObservedNetworks;contextActive:network.menuOpen&&network.selectedMode==="wifi"}
    QtObject{id:source;property var wifiActions:owner;property var wifiObservedDevice:device;property var wifiObservedNetworks:[a,b,c,d];property bool wifiObservedEnabled:true;property var wifiObservedActive:a.connected?a:null;property real observedWifiLinkMbps:144;property var wiredObservedDevices:[];property bool ethernetSampleKnown:true;property bool ethernetObservedConnected:false;property string ethernetObservedName:"";property real ethernetObservedMbps:-1;function requestWifiNetwork(n){return owner.request(n)}}
    NetworkW{id:network;screen:Quickshell.screens[0];networkSource:source;menuOpen:true}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const x of i.children??[]){const v=find(x,n);if(v)return v;}return null}
    function get(n){return find(network.contentItem,n)}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function check(ok,msg){if(!ok){console.error("NETWORK_CONNECT_SATELLITE_FAIL",stage,msg);Qt.exit(1)}return ok}
    function headingGlow(item,face){if(!item)return null;if(item.safeSource===face&&item.resolvedGlowColor!==undefined)return item;for(const child of item.children??[]){const found=headingGlow(child,face);if(found)return found;}return null;}
    function headingTier(color){const title=get("managedDefaultHeading"),glow=headingGlow(title,title?.face);return title&&Qt.colorEqual(title.color,color)&&title.face.text.includes('<font color="#ffffff">//</font>')&&title.face.text.includes('<font color="#ffffff">-</font>')&&title.glowLayout===null&&glow&&Qt.colorEqual(glow.resolvedGlowColor,color);}
    function satellite(index){return get("networkConnectSatellite_"+index)}
    Timer{interval:150;repeat:true;running:true;onTriggered:{
        if(h.capturing)return;if(++h.ticks>110){h.check(false,"timeout");return;}
        const icon=satellite(0),btn=get("networkDeviceAction_0");
        if(h.stage===0){if(!icon||!satellite(1)||!satellite(2))return;h.mediumWidth=btn.width;
            const title=get("managedDefaultHeading");if(!h.check(title&&String(title.color)==="#dcf3fa"&&title.text.includes('<font color="#ffffff">//</font>'),"Wi-Fi heading neutral with white slash while disconnected"))return;
            const savedFace=get("networkDeviceSelect_0"),savedName=get("networkDeviceName_0"),unsavedFace=get("networkDeviceSelect_3"),unsavedName=get("networkDeviceName_3");
            if(!unsavedFace||!unsavedName)return;
            if(!h.check(get("networkDeviceStatus_0").text==="SAVED"&&String(get("networkDeviceStatus_0").color)==="#5b5fd4"&&Qt.colorEqual(savedFace.border.color,Components.Colors.blue)&&Qt.colorEqual(savedName.color,Components.Colors.blue)&&Qt.colorEqual(savedName.halo(savedName.color),Components.Colors.blue)&&!savedFace.hovered&&Qt.colorEqual(unsavedFace.border.color,Components.Colors.rose)&&Qt.colorEqual(unsavedName.color,Components.Colors.white)&&Qt.colorEqual(get("networkDeviceStatus_3").color,Components.Colors.cyan),"Saved name/rim/status blue, matching hash; unsaved name and rim unchanged"))return;
            savedFace.parent.grabToImage(img=>img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/network-saved-blue.png"));
            unsavedFace.parent.grabToImage(img=>img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/network-unsaved-original.png"));
            const hash=h.find(btn,"networkConnectionSatelliteHash");
            if(!h.check(!icon.parent.layer.enabled&&btn.primaryGlowSource===null&&
                    (Quickshell.env("PA_EXPECT_RHI")!=="1"||hash&&hash.safeSource?.objectName==="networkConnectionSatelliteMask"&&hash.safeSource.visible===false&&hash.sourceAttached&&hash.z<icon.parent.z),
                    "RHI single native glyph and lifetime-safe pure sampled blur"))return;
            if(!h.check(icon.whiteWaves&&h.find(icon,"networkWaveGlyph").color===Components.Colors.white&&btn.iconConnect&&btn.width<90&&icon.stateName==="medium"&&icon.marks.length===5&&icon.width===satellite(1).width&&btn.width===get("networkDeviceAction_1").width&&icon.foregroundOverride.toString()==="#55cfca"&&satellite(1).foregroundOverride.toString()==="#f2be4e"&&satellite(1).stateName==="weak"&&!satellite(1).mutedObservation&&satellite(2).stateName==="unknown"&&satellite(2).mutedObservation&&!satellite(2).waiting,"actual medium, measured zero and unknown distinguishable"))return;
            h.capture(btn,"satellite-medium-button",10);return;}
        if(h.stage===10){a.signalStrength=.34;a.connected=true;h.stage=100;return;}
        if(h.stage===100){if(!h.check(btn.disconnecting&&!btn.hovered&&String(icon.foregroundOverride)==="#ed981a"&&btn.width===h.mediumWidth&&get("networkDeviceSignalValue_0").text==="34"&&get("networkDeviceRxLink_0").text.includes("144")&&get("networkModeLinkReadout").runs(false).includes('<font color="'+String(Components.Colors.white)+'">144</font>')&&String(get("managedDefaultHeading").color)==="#ed981a"&&String(get("networkDeviceSelect_0").border.color)==="#ed981a"&&String(get("networkDeviceSelect_0").color)==="#16051f"&&String(get("networkDeviceName_0").color)==="#ed981a"&&String(get("networkDeviceStatus_0").color)==="#55cfca"&&(Quickshell.env("PA_EXPECT_RHI")!=="1"||h.headingTier(Components.Colors.orange)),"connected idle measured tier; percentage before exact RX link"))return;const status=get("networkModeStatus"),literal=get("networkDeviceName_0");if(!h.check(status.face.documentSelectionValue===status.text&&(status.color===Components.Colors.white||status.face.text.includes('<font color="'+String(Components.Colors.white)+'">//</font>')),"actual connection separator"))return;if(!h.check(literal&&literal.renderedPlain.endsWith("…")&&literal.face.text.endsWith('<font color="'+String(Components.Colors.white)+'">…</font>')&&literal.face.documentSelectionValue===literal.text,"actual compact generated white ellipsis and unchanged identity"))return;h.capture(get("networkWindowFrame"),"network-hash-list",1002);return;}
        if(h.stage===1002){h.capture(get("managedDefaultHeading"),"network-heading-orange",1001);return;}
        if(h.stage===1001){if(!h.check(get("networkDeviceSignalValue_0").face.documentSelectionValue==="34"&&get("networkDeviceSignalValue_0").halo(get("networkDeviceSignalValue_0").color)===get("networkDeviceSignalValue_0").color&&(Quickshell.env("PA_EXPECT_RHI")!=="1"||get("networkDeviceSignalValue_0").glowReady),"actual signal text hash exact data and renderer"))return;h.capture(btn,"satellite-disconnect-idle",101);return;}
        if(h.stage===101){a.connected=false;a.signalStrength=.82;h.stage=1;return;}
        if(h.stage===1){if(!h.check(icon.stateName==="strong"&&icon.marks.length===7&&btn.width===h.mediumWidth&&icon.parent.scale===1&&icon.width<=btn.width&&icon.foregroundOverride.toString()==="#c74ec7"&&h.connects===0,"actual dynamic strength tier and compact full mark bounds"))return;
            h.capture(btn,"satellite-strong-button",110);return;}
        if(h.stage===110){const row=get("networkDeviceSelect_0");pointer.mouseMove(row,3,20,0,Qt.NoButton,Qt.NoModifier);h.stage=111;return;}
        if(h.stage===111){const row=get("networkDeviceSelect_0");if(!h.check(row.hovered&&!row.selected&&Qt.colorEqual(row.color,Components.Colors.yellow)&&Qt.colorEqual(row.border.color,Components.Colors.orange)&&Qt.colorEqual(get("networkDeviceName_0").color,Components.Colors.orange)&&Qt.colorEqual(get("networkDeviceStatus_0").color,Components.Colors.orange),"full yellow / orange row on pointer hover"))return;h.capture(row.parent,"network-row-hover",112);return;}
        if(h.stage===112){const pt=btn.mapToItem(network.contentItem,btn.width/2,btn.height/2);pointer.mouseMove(network.contentItem,pt.x,pt.y,0,Qt.NoButton,Qt.NoModifier);h.stage=113;return;}
        if(h.stage===113){if(!h.check(btn.hovered&&Qt.colorEqual(btn.color,Components.Colors.yellow)&&Qt.colorEqual(btn.border.color,Components.Colors.orange)&&Qt.colorEqual(icon.foregroundOverride,Components.Colors.orange)&&Qt.colorEqual(btn.satelliteGlow,Components.Colors.orange)&&icon.marks.length===7,"Connect full yellow hover / orange measured satellite and rim"))return;h.capture(btn,"network-connect-hover",11);return;}
        if(h.stage===11){const row=get("networkDeviceSelect_0");if(!h.check(pointer.mouseClick(row,42,15,Qt.LeftButton,Qt.NoModifier,0)&&h.connects===0,"select row info does not connect"))return;h.stage=12;return;}
        if(h.stage===12){const row=get("networkDeviceSelect_0"),detail=get("networkInfoValue_0_SIGNAL"),heading=get("networkInfoHeading_0"),divider=get("networkDeviceDetailsDivider_0");if(!detail||!heading||!divider)return;if(!h.check(row.selected&&row.height>42&&row.height===row.parent.height&&get("networkDeviceDetailsDivider_0")?.visible&&get("networkDeviceDetailsDivider_0").y===41&&heading.mapToItem(row.parent,0,0).y===divider.y+divider.height+4&&row.parent.infoTopGap===4&&Qt.colorEqual(get("networkDeviceDetailsDivider_0").color,Components.Colors.magenta)&&Qt.colorEqual(row.color,Components.Colors.yellow)&&Qt.colorEqual(row.border.color,Components.Colors.magenta)&&Qt.colorEqual(get("networkDeviceStatus_0").color,Components.Colors.magenta)&&Qt.colorEqual(detail.color,Components.Colors.magenta),"complete expanded selected yellow/magenta including real information"))return;if(!h.check(network.currentHeadingInk===Components.Colors.blue&&get("networkModeHeading").color===network.currentHeadingInk,"selected exact inactive saved profile blue heading"))return;h.capture(row.parent,"network-row-selected",2);return;}
        if(h.stage===2){if(!h.check(h.click(btn)&&h.connects===1&&owner.pendingTarget===a&&icon.waiting&&icon.stateName==="strong","explicit compact satellite opens actual native action, measured tier remains while pending"))return;if(!h.check(icon.foregroundOverride.toString()==="#c74ec7"&&!btn.primaryGlowEnabled,"pending magenta single-source artwork"))return;h.firstPulse=icon.waitPulse;h.capture(icon,"satellite-pending-high",3);return;}
        if(h.stage===3){if(icon.waitPulse>.50)return;
            if(!h.check(icon.waiting&&icon.waitPulse<1&&icon.waitPulse>.3,"actual pending pulse changes rendered satellite opacity"))return;
            h.capture(icon,"satellite-pending-low",31);return;}
        if(h.stage===31){a.connected=true;a.stateChanging=false;h.stage=4;return;}
        if(h.stage===4){
            const face=get("networkDeviceSelect_0"),name=get("networkDeviceName_0"),status=get("networkDeviceStatus_0");
            if(!h.check(!!icon&&btn.labelText==="DISCONNECT"&&btn.disconnecting&&btn.width===h.mediumWidth&&owner.phase==="idle"&&!icon.waiting&&String(name.color)==="#c74ec7"&&String(face.border.color)==="#c74ec7"&&String(status.color)==="#c74ec7"&&status.text==="CONNECTED"&&String(get("managedDefaultHeading").color)==="#c74ec7","selected connected row keeps magenta state with real connected text"))return;
            if(!h.check(Quickshell.env("PA_EXPECT_RHI")!=="1"||h.headingTier(Components.Colors.magenta),"single source and white punctuation follow strong tier"))return;h.capture(get("managedDefaultHeading"),"network-heading-magenta",399);return;}
        if(h.stage===399){a.signalStrength=.34;h.stage=400;return;}
        if(h.stage===400){const row=get("networkDeviceSelect_0");if(!h.check(row.selected&&Qt.colorEqual(row.border.color,Components.Colors.magenta)&&Qt.colorEqual(get("networkDeviceName_0").color,Components.Colors.magenta),"selected overrides changing connected tier"))return;if(!h.check(pointer.mouseClick(row,42,15,Qt.LeftButton,Qt.NoModifier,0),"deselect actual row"))return;const mode=get("networkMode_wifi");pointer.mouseMove(mode,mode.width/2,mode.height/2,0,Qt.NoButton,Qt.NoModifier);h.stage=40;return;}
        if(h.stage===40){const face=get("networkDeviceSelect_0"),name=get("networkDeviceName_0"),status=get("networkDeviceStatus_0");
            if(!h.check(icon.stateName==="low"&&icon.marks.length===3&&btn.width===h.mediumWidth&&!face.selected&&String(face.border.color)==="#ed981a"&&String(name.color)==="#ed981a"&&status.text==="CONNECTED"&&String(get("managedDefaultHeading").color)==="#ed981a","deselected connected lower tier restores dynamic identity"))return;
            const row=get("networkDeviceSelect_0");pointer.mouseMove(row,3,20,0,Qt.NoButton,Qt.NoModifier);h.stage=401;return;}
        if(h.stage===401){const row=get("networkDeviceSelect_0");if(!h.check(row.hovered&&Qt.colorEqual(row.color,Components.Colors.yellow),"connected row hover before churn"))return;h.churnRow=row;h.churnCount=0;h.stage=402;return;}
        if(h.stage===402){const row=get("networkDeviceSelect_0");if(!h.check(row===h.churnRow&&row.hovered&&!row.selected&&Qt.colorEqual(row.color,Components.Colors.yellow)&&Qt.colorEqual(row.border.color,Components.Colors.orange),"same stationary hover through refresh "+h.churnCount))return;
            if(h.churnCount++<12){a.signalStrength=h.churnCount%2?.72:.34;source.wifiObservedNetworks=[a,b,c];owner.refreshRows();return;}
            a.signalStrength=.34;h.stage=41;return;}
        if(h.stage===41){pointer.mouseMove(btn,btn.width/2,btn.height/2,0,Qt.NoButton,Qt.NoModifier);h.stage=42;return;}
        if(h.stage===42){if(!h.check(btn.disconnectHovered&&String(icon.foregroundOverride)==="#d16041"&&String(btn.border.color)==="#d16041"&&Qt.colorEqual(btn.color,Components.Colors.yellow)&&!icon.waiting,"actual pointer hover red, stable measured tier"))return;h.capture(btn,"satellite-disconnect-hover",43);return;}
        if(h.stage===43){if(!h.check(h.click(btn)&&h.disconnects===1&&!a.connected,"actual native disconnect click"))return;h.stage=44;return;}
        if(h.stage===44){const savedFace=get("networkDeviceSelect_0"),savedName=get("networkDeviceName_0");if(!h.check(btn.labelText==="CONNECT"&&btn.width===h.mediumWidth&&!btn.disconnecting&&String(get("managedDefaultHeading").color)==="#dcf3fa"&&Qt.colorEqual(savedFace.idlePrimaryColor,Components.Colors.blue)&&Qt.colorEqual(savedName.halo(Components.Colors.blue),Components.Colors.blue),"fixed footprint restored connect; idle saved semantic restored"))return;
            if(!h.check(h.click(get("networkWifiScan"))&&device.scannerEnabled,"explicit scan"))return;h.stage=5;return;}
        if(h.stage===5){if(!h.check(h.click(get("networkWifiScan"))&&!device.scannerEnabled,"explicit scan stop"))return;h.stage++;return;}
        if(h.stage===6){const stale=satellite(3);if(!stale)return;if(!h.check(stale.stateName==="medium"&&stale.mutedObservation&&!stale.waiting&&owner.displayRows[3].retained===true,"last-seen strength muted and not animated"))return;
            if(!h.check(h.click(get("networkMode_ethernet")),"actual Ethernet mode click"))return;h.stage++;return;}
        if(h.stage===7){if(!h.check(String(get("managedDefaultHeading").color)==="#dcf3fa"&&get("managedDefaultHeading").text.includes("ETHERNET"),"wired disconnected neutral, no invented signal"))return;source.ethernetObservedConnected=true;h.stage++;return;}
        if(h.stage===8){if(!h.check(String(get("managedDefaultHeading").color)==="#55cfca"&&h.click(get("networkMode_bluetooth")),"actual wired link cyan"))return;h.stage++;return;}
        if(h.stage===9){if(!h.check(String(get("managedDefaultHeading").color)==="#55cfca"&&get("managedDefaultHeading").text.includes("BLUETOOTH"),"Bluetooth heading remains independent"))return;console.info("NETWORK_CONNECT_SATELLITE_PASS");Qt.quit();}
    }}
}
