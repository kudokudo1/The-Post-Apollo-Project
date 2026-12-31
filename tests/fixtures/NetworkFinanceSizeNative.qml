import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"
import "services/tesseract" as Spatial
import "widgets/FinanceChassisPolicy.js" as Chassis
ShellRoot{
    id:h
    readonly property bool cold:Quickshell.env("PA_NETWORK_SIZE_PHASE")==="restore"
    property int stage:0
    property int ticks:0
    property int framesWait:0
    property int captures:0
    property var custom:null
    property int profileReads:0
    TestEvent{id:pointer}
    TestCase{id:keys;when:false}
    Spatial.WidgetGeometryStore{id:store}
    QtObject{id:legacyStore;property string storageState:"ready";property string errorCode:"";property int writes:0
        function recordForOutput(id,output){return {level:"fixed",position:{output:output,x:17,y:21},positionLocked:true,dimensionLocked:true,positionDeferred:false}}
        function save(id,r){writes++;return false}
    }
    QtObject{id:row;property string name:"Fictional exact wireless";property bool connected:true;property bool known:true;property bool stateChanging:false;property real signalStrength:.75;property var nmSettings:[{uuid:"01000000-0000-4000-8000-000000000001"}]}
    QtObject{id:source;property var wifiActions:null;property var wifiObservedDevice:({name:"fixturewifi"});property var wifiObservedNetworks:[row];property bool wifiObservedEnabled:true;property var wifiObservedActive:row;property real observedWifiLinkMbps:300;property var wiredObservedDevices:[];property bool ethernetSampleKnown:true;property string ethernetObservedName:"";property bool ethernetObservedConnected:false;property real ethernetObservedMbps:-1;property bool connectionEditorBusy:false;property string connectionEditorNotice:"";function requestConnectionManager(){return false}}
    QtObject{id:profiles;function submit(r,done){h.profileReads++;done({ok:true,profiles:[],devices:[],owner:":fixture"})}}
    PanelWindow{
        id:topbar;screen:Quickshell.screens[0];anchors{top:true;left:true;right:true}
        implicitHeight:70;exclusiveZone:70;WlrLayershell.layer:WlrLayer.Bottom;color:"#100a18"
    }
    FinanceW{id:finance;screen:topbar.screen;chassisTopY:9;dockCenterX:250;keyboardActive:false;menuOpen:!h.cold}
    NetworkW{id:network;screen:topbar.screen;launcherOutput:topbar.screen;launcherFace:Qt.rect(screen.width-260,8,120,50);dockTopReservation:70;networkSource:source;profileTransport:profiles;geometryStore:store}
    NetworkW{id:legacy;screen:topbar.screen;networkSource:source;geometryStore:legacyStore}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const a of i.children??[]){const b=find(a,n);if(b)return b;}return null}
    function get(n){return find(network.contentItem,n)}
    function check(ok,why){if(!ok){console.error("NETWORK_FINANCE_SIZE_FAIL",stage,why);Qt.exit(1)}return ok}
    function click(i,button=Qt.LeftButton){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,button,Qt.NoModifier,0)}
    function exact(level){
        const wanted=Chassis.frame(level,network.screen.width,network.availableHeight,12,9,8,"finance"),frame=get("networkWindowFrame");
        return network.chassisLevel===level&&network.frameWidth===wanted.width&&network.frameHeight===wanted.height
            &&frame&&frame.width===wanted.width&&frame.height===wanted.height&&frame.y===9&&network.width===network.implicitWidth&&network.height===network.implicitHeight;
    }
    function settled(){return network.width===network.implicitWidth&&network.height===network.implicitHeight&&get("networkWindowFrame")?.width===network.frameWidth&&get("networkWindowFrame")?.height===network.frameHeight}
    function drag(slider,goal){const t=find(slider,"selectorHardwareThumb");if(!t)return false;const p=t.mapToItem(slider,t.width/2,t.height/2);const dest=p.y+slider.handleYForValue(goal)-slider.handleYForValue(slider.currentValue);keys.mousePress(slider,p.x,p.y);keys.mouseMove(slider,p.x,dest,20,Qt.LeftButton);keys.mouseRelease(slider,p.x,dest);return true}
    Timer{interval:250;repeat:true;running:true;onTriggered:{
        if(++h.ticks>160){h.check(false,"timeout");return}
        if(!network.placementOwner.ready||!legacy.placementOwner.ready)return;
        if(h.cold){
            const p=network.placementOwner,r=store.document.records.network;
            if(!h.check(store.storageState==="ready"&&network.chassisLevel==="expanded"&&p.requestedPosition?.x===r.position.x&&p.requestedPosition?.y===r.position.y&&p.positionLocked&&p.dimensionLocked&&!network.menuOpen,"cold canonical geometry restored without auto-open"))return;
            console.info("NETWORK_FINANCE_SIZE_RESTORE_PASS");Qt.quit();return;
        }
        if(h.stage===0){
            if(!h.check(legacy.chassisLevel==="compact"&&legacy.placementOwner.requestedPosition?.x===17&&legacy.placementOwner.positionLocked&&legacy.placementOwner.dimensionLocked&&legacyStore.writes===0&&!legacy.menuOpen,"legacy fixed migrates only to Finance Compact, keeps custom location/locks"))return;
            network.menuOpen=true;h.stage++;return;
        }
        if(h.stage===1){
            const n=get("networkWindowFrame"),f=find(finance.contentItem,"financeManagedFrame");if(!n||!f||!settled())return;
            if(!h.check(exact("compact")&&network.frameWidth===finance.frameWidth&&network.frameHeight===Math.min(finance.frameHeight,network.availableHeight-17)&&network.frameTopInset===finance.frameTopInset&&network.margins.top===finance.margins.top&&n.y===f.y&&n.y===9,"exact Finance compact and top-edge parity"))return;
            console.info("NETWORK_FINANCE_EDGE_READY",network.screen.width,network.screen.height,finance.margins.left,network.placementOwner.left,network.frameWidth,network.frameHeight,n.y,f.y);
            h.stage++;return;
        }
        if(h.stage===2){if(++h.captures<6)return;finance.menuOpen=false;const gear=get("networkDeviceGear_0");if(!h.check(gear?.interactive&&gear.x+gear.width<=gear.parent.width&&h.click(gear),"actual compact row gear inside pane"))return;h.stage++;return;}
        if(h.stage===3){if(!h.check(network.savedProfilesMode&&h.profileReads===1&&h.click(get("networkProfilesBack"))&&!network.savedProfilesMode,"compact profile back"))return;
            const p=network.placementOwner;if(!h.check(p.request(network.screen.name,Math.max(0,p.left-40),24),"custom move before resize"))return;h.custom=JSON.parse(JSON.stringify(p.requestedPosition));
            const cube=get("managedHeaderCube");if(!h.check(h.click(cube,Qt.MiddleButton),"actual Network Tesseract cube"))return;h.stage++;return;}
        if(h.stage===4){const slider=get("tesseractSizeSlider");if(!slider||!slider.visible)return;const frame=get("networkWindowFrame");if(!h.check(frame.tesseractResizeStops.length===5&&slider.maximumValue===100&&h.drag(slider,38),"real slider off-notch pointer"))return;h.stage++;return;}
        if(h.stage===5){if(!settled())return;if(network.sizeTick===0&&h.framesWait++<3){h.stage=4;return;}if(!h.check(network.sizeTick>=36&&network.sizeTick<=40&&network.chassisLevel==="expanded"&&network.frameWidth===network.sizeStops[1].width&&network.placementOwner.requestedPosition.x===h.custom.x,"continuous width/height and independent requested origin"))return;
            get("managedWidgetChrome").stepSize(1);h.stage++;return;}
        if(h.stage===6){if(!settled())return;if(!h.check(exact("tall")&&network.sizeTick===50,"Finance Tall stop"))return;get("managedWidgetChrome").stepSize(1);h.stage++;return;}
        if(h.stage===7){if(!settled())return;if(!h.check(exact("large")&&network.sizeTick===75,"Finance Large stop"))return;get("managedWidgetChrome").stepSize(1);h.stage++;return;}
        if(h.stage===8){if(!settled())return;if(!h.check(exact("fullscreen")&&network.sizeTick===100&&network.placementOwner.left===0&&!network.placementOwner.movable&&network.placementOwner.requestedPosition.x===h.custom.x,"Finance Full, independent preserved custom origin"))return;get("managedWidgetChrome").stepSize(-1);h.stage++;return;}
        if(h.stage===9){if(!settled())return;if(!h.check(exact("large")&&network.placementOwner.custom&&network.placementOwner.requestedPosition.x===h.custom.x&&network.selectedMode==="wifi","restore regular geometry/mode"))return;if(!h.check(network.requestChassisLevel("expanded"),"expanded preset"))return;h.stage++;return;}
        if(h.stage===10){if(!settled())return;if(!h.check(exact("expanded")&&network.placementOwner.locks(true,true)&&!network.requestSizeTick(75)&&network.placementOwner.save(false),"actual owner lock and independent explicit save"))return;h.stage++;return;}
        if(h.stage===11){if(store.storageState==="saving")return;const r=store.document.records.network;if(!h.check(store.storageState==="ready"&&r?.level==="expanded"&&r.positionLocked&&r.dimensionLocked&&!store.document.records.finance,"canonical Network-only record"))return;console.info("NETWORK_FINANCE_SIZE_PASS");Qt.quit();}
    }}
}
