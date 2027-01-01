import QtQuick
import QtQuick.Window
import QtTest
import Quickshell
import "widgets"
import "modules" as Mods
import "components"
import qs.services.input

// Real Console owner and dock. Collector is an inert, synthetic read-only
// service; no user hardware, accounts, or actual process operations.
ShellRoot {
    id:root
    property var owner:null
    property int phase:0
    property int tick:0
    property int passes:0
    property double releaseAt:0
    property double frameAt:0
    property double hideAt:0
    property bool pendingDockFrame:false
    TestEvent{id:pointer}
    QtObject {
        id: telemetry
        property var thermalRows: []
        property var fanRows: []
        property var systemRows: [{id:"system:cpu", category:"CPU", usage:37}]
        property var psuSystemRow: null
        property var observationHistoryBank: null
        property var monitorSettlement: ({})
        property bool loading: true
        property int detailPublishedAttempt: 0
        property int configureCalls: 0
        property int refreshCalls: 0
        property var acquisitionAccounting: ({attempts:0})
        property var history: []
        property string trendKind: ""
        property string trendId: ""
        property var trendRows: []
        function selectObservationTrend(kind,id) {
            if (trendKind===kind && trendId===id) return false
            trendKind=kind; trendId=id; trendRows=[]
            return true
        }
        function readObservationTrend(kind,id) { return kind===trendKind&&id===trendId ? trendRows : [] }
        signal refreshed()
        function configureObservationHistory(capacity, gap) {
            if (monitorSettlement || loading || observationHistoryBank || capacity!==128 || gap!==6000) return false
            configureCalls++
            observationHistoryBank = ({capacity:capacity})
            return true
        }
        function readObservationHistory() { return history }
        function refresh() { refreshCalls++ }
    }

    PanelWindow {
        id:dockWindow
        screen:Quickshell.screens[0];anchors.top:true;anchors.left:true;anchors.right:true
        implicitHeight:70;exclusiveZone:70;color:"#28313a";visible:true
        Mods.Cpu {
            id:dock;x:100;y:10;width:70;height:50;cpuPlusWindow:root.owner
            readonly property var frameWindow:Window.window
        }
    }
    Component {
        id:cpu
        CpuPlusW {
            screen:Quickshell.screens[0];launcherOutput:Quickshell.screens[0]
            dockTopReservation:70;rcaTopReservation:70;systemTelemetry:telemetry;fanControl:null
        }
    }
    Component.onCompleted:owner=cpu.createObject(root)
    Connections {
        target:root.owner
        function onVisibleChanged() {
            if(!root.owner.visible&&!root.owner.menuOpen)root.hideAt=Date.now()
        }
    }
    Connections {
        target:dock.frameWindow
        function onFrameSwapped() {
            if(root.pendingDockFrame&&!dock.open){
                root.frameAt=Date.now();root.pendingDockFrame=false
            }
        }
    }
    function find(item,name) {
        if(!item)return null;if(item.objectName===name)return item;
        for(const c of item.children||[]){const v=find(c,name);if(v)return v}return null;
    }
    function fail(reason){console.error("CONSOLE_CLOSE_FAIL "+reason);Qt.exit(1);return false;}
    function state(){
        return [owner.menuOpen,owner.visible,dock.open,dock.pressed,dock.hovered,
            dock.color.toString(),find(dock,"apolloConsoleArtwork").artworkState,
            owner.contentItem.visible,owner.focusable];
    }
    function checkClosed(){
        const s=state();
        return (!s[0]&&!s[2]&&!s[3]&&Qt.colorEqual(dock.color,Colors.black)
            &&s[6]==="idle"&&!owner.visible&&owner.mask.width===0)
            ||fail("closed "+JSON.stringify(s));
    }
    function count(item){let n=1;for(const c of item.children||[])n+=count(c);return n;}
    function findAll(item,name,out=[]){if(!item)return out;if(item.objectName===name)out.push(item);for(const c of item.children||[])findAll(c,name,out);return out}
    function checkPages(kitty,middle,compact) {
        const k=findAll(owner.contentItem,"cpuPlusKittyScrollPageLoader");
        const m=findAll(owner.contentItem,"cpuPlusScrollModePageLoader");
        const t=find(owner.contentItem,"timeSettingsCompactLoader");
        return k.length===3&&m.length===3&&!!t
            &&k.every(v=>!!v.item===kitty)&&m.every(v=>!!v.item===middle)&&!!t.item===compact;
    }
    function click(){return pointer.mouseClick(dock,35,25,Qt.LeftButton,Qt.NoModifier,0);}
    Timer {
        interval:300;running:true;repeat:true
        onTriggered:{
            if(++root.tick>130){root.fail("timeout "+root.phase);return}
            if(!root.owner||!dockWindow.visible&&root.phase<4)return;
            const mode=Math.floor(root.passes/2)%7;
            if(root.phase===0){
                root.owner.selectedModeIndex=mode;
                if(mode===3)root.owner.systemSubMode=root.passes%2===0?"ALL":"MEMORY";
                if(!root.click()){root.fail("open pointer");return}
                root.phase=1;return;
            }
            if(root.phase===1){
                if(!root.owner.menuOpen||!dock.open||!root.owner.visible)return;
                if(root.passes===0){
                    const census=root.count(root.owner.contentItem);
                    if(census>=30000||!root.checkPages(false,false,false)){root.fail("hidden panes eagerly constructed "+census);return}
                    console.info("CONSOLE_CLOSE_TIMING census="+census);
                }
                root.releaseAt=Date.now();root.pendingDockFrame=true;root.frameAt=0;root.hideAt=0;
                const click=root.passes%2===0;
                if(click){if(!root.click()){root.fail("close pointer");return}}
                else root.owner.close();
                console.info("CONSOLE_CLOSE_TIMING mode="+mode+" route="+(click?"dock":"owner")
                    +" handlerMs="+(Date.now()-root.releaseAt)+" state="+JSON.stringify(root.state()));
                if(!root.checkClosed())return;
                if(root.passes===14){
                    // Both actual pointer releases occur before queued retirement.
                    if(!root.click()||!root.owner.menuOpen||!root.owner.visible||!root.owner.contentItem.visible){
                        root.fail("rapid reopen");return;
                    }
                    root.phase=3;return;
                }
                root.phase=2;return;
            }
            if(root.phase===2){
                if(!root.checkClosed())return;
                if(root.pendingDockFrame||root.owner.visible)return;
                console.info("CONSOLE_CLOSE_FRAME mode="+mode+" ms="+(root.frameAt-root.releaseAt)
                    +" hiddenMs="+(root.hideAt-root.releaseAt));
                root.passes++;root.phase=0;return;
            }
            if(root.phase===3){
                if(!root.owner.menuOpen||!root.owner.visible||!dock.open||!root.owner.contentItem.visible){
                    root.fail("stale close");return;
                }
                root.owner.selectedModeIndex=6;root.owner.settingsSubMode="MOUSE";
                root.phase=4;return;
            }
            if(root.phase===4){
                const filter=root.findAll(root.owner.contentItem,"cpuPlusKittyScrollFilter").find(v=>v.visible);
                if(!filter||!filter.visible||!filter.available)return;
                filter.leftClicked(null); // already guarded real filter action
                if(!KittyScrollSettings.terminalMode){root.fail("Kitty route");return}
                root.phase=5;return;
            }
            if(root.phase===5){
                if(!root.checkPages(true,false,false)){root.fail("Kitty pages");return}
                if(KittyScrollSettings.busy)return;
                const filter=root.findAll(root.owner.contentItem,"cpuPlusMiddleClickFilter").find(v=>v.visible);
                if(!filter||!filter.available)return;
                filter.leftClicked(null);
                if(!ScrollModeSettings.modePage||KittyScrollSettings.terminalMode){root.fail("middle route");return}
                root.phase=6;return;
            }
            if(root.phase===6){
                if(!root.checkPages(false,true,false)){root.fail("middle pages");return}
                if(ScrollModeSettings.busy)return;
                const filter=root.findAll(root.owner.contentItem,"cpuPlusMiddleClickFilter").find(v=>v.visible);
                if(!filter||!filter.available)return;
                filter.leftClicked(null);
                if(ScrollModeSettings.modePage){root.fail("middle close");return}
                root.owner.settingsSubMode="TIME";
                root.phase=7;return;
            }
            if(root.phase===7){
                if(!root.checkPages(false,false,false)){root.fail("hidden pages after settings switch");return}
                const loader=root.find(root.owner.contentItem,"timeSettingsCompactLoader");
                if(!loader||!loader.parent.visible)return;
                loader.parent.settingsSection="visual";
                root.phase=8;return;
            }
            if(root.phase===8){
                const loader=root.find(root.owner.contentItem,"timeSettingsCompactLoader");
                if(!loader.item||loader.item.settingsSection!=="visual"){root.fail("compact visual");return}
                loader.parent.settingsSection="sync";
                root.phase=9;return;
            }
            if(root.phase===9){
                const loader=root.find(root.owner.contentItem,"timeSettingsCompactLoader");
                if(!loader.item||loader.item.settingsSection!=="sync"){root.fail("compact sync");return}
                loader.parent.settingsSection="all";
                root.phase=10;return;
            }
            if(root.phase===10){
                if(!root.checkPages(false,false,false)){root.fail("compact retired");return}
                root.owner.close();
                if(!root.checkClosed())return;
                console.info("CONSOLE_CLOSE_LAZY_PASS");Qt.exit(0);
            }
        }
    }
}
