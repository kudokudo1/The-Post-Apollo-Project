import QtQuick
import QtQuick.Window
import QtTest
import Quickshell
import "widgets"
import "modules" as Mods
import "components"
import qs.services.social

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
    readonly property bool baseline: Quickshell.env("PA_CONSOLE_AREA_BASELINE")==="1"
    property var idSelector:null
    property var idDetails:null
    property var localSelector:null
    property var localDetails:null
    property var savedCreationField:null
    property var savedNameField:null
    property string creationDraft:""
    property string nameDraft:""
    property string snapshotBefore:""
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
    function paneFor(slot,propertyName) {
        let v=slot;
        while(v&&typeof v[propertyName]==="undefined")v=v.parent;
        return v;
    }
    function slot(prefix,role) {
        return findAll(owner.contentItem,prefix+"_"+role).find(v=>v.active);
    }
    function exactAreas(prefix) {
        return ["overview","selector","details"].every(role=>{
            const slots=findAll(owner.contentItem,prefix+"_"+role);
            return slots.length===3&&slots.filter(v=>v.item!==null).length===1
                &&slots.filter(v=>v.active).length===1;
        });
    }
    function findVisible(item,predicate) {
        if(!item)return null;
        if(item.visible&&predicate(item))return item;
        for(const c of item.children||[]){const v=findVisible(c,predicate);if(v)return v;}
        return null;
    }
    function reveal(pane,item,scrollName) {
        const scroll=find(pane,scrollName);
        if(!scroll||!item)return false;
        const center=item.mapToItem(scroll.contentItem,item.width/2,item.height/2);
        scroll.contentY=Math.max(0,Math.min(Math.max(0,scroll.contentHeight-scroll.height),center.y-scroll.height/2));
        return true;
    }
    function tap(item) {
        return !!item&&item.visible&&pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);
    }
    function enterText(field,text) {
        // A private layer-shell fixture has no real keyboard seat; use the
        // actual native Qt TextInput edit method after clicking the field.
        // This is not a provider or document-state shortcut.
        if(!tap(field))return false;
        const input=findVisible(field,i=>typeof i.insert==="function"&&typeof i.cursorPosition==="number");
        if(!input)return false;
        input.forceActiveFocus();
        input.insert(input.cursorPosition,text);
        return field.text.includes(text);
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
                    if(!root.baseline&&(census>=23500||!root.exactAreas("cpuIdArea")||!root.exactAreas("cpuLocalArea"))){root.fail("unused area trees constructed "+census);return}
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
                if(root.baseline){console.info("CONSOLE_AREA_LIFETIME_PASS baseline");Qt.exit(0);return}
                root.owner.selectMode(5);root.owner.selectLocalManagementSection("IDS");
                root.phase=4;return;
            }
            if(root.phase===4){
                const slot=root.slot("cpuIdArea","selector");
                const details=root.slot("cpuIdArea","details");
                if(!slot||!slot.item||!slot.visible||!details||!details.item||!SocialIdentityStore.snapshot.writable)return;
                root.idSelector=root.paneFor(slot,"creatingId");
                root.idDetails=root.paneFor(details,"detailEditor");
                root.snapshotBefore=JSON.stringify(SocialIdentityStore.document);
                const create=root.findVisible(slot.item,i=>i.label==="+ NEW ID");
                if(!root.tap(create)||!root.idSelector.creatingId){root.fail("actual New ID pointer");return}
                root.savedCreationField=root.idSelector.newIdNameField;
                root.phase=5;return;
            }
            if(root.phase===5){
                const field=root.savedCreationField;
                if(!field||!field.visible)return;
                if(!root.enterText(field,"DR")){root.fail("native creation field edit");return}
                root.creationDraft=field.text;
                if(!root.creationDraft){root.fail("new ID draft/input focus");return}
                root.owner.close();
                if(!root.checkClosed()||!root.click()){root.fail("close/reopen editing");return}
                root.phase=6;return;
            }
            if(root.phase===6){
                if(!root.owner.visible)return;
                if(root.idSelector.newIdNameField!==root.savedCreationField||!root.idSelector.creatingId
                        ||root.savedCreationField.text!==root.creationDraft){root.fail("draft retired on reopen");return}
                const cancel=root.findVisible(root.slot("cpuIdArea","selector").item,i=>i.label==="CANCEL NEW ID");
                if(!root.reveal(root.idSelector,cancel,"cpuplusScrollIdManagementPane")){root.fail("cancel target not in scroll");return}
                root.phase=60;return;
            }
            if(root.phase===60){
                const cancel=root.findVisible(root.slot("cpuIdArea","selector").item,i=>i.label==="CANCEL NEW ID");
                const clicked=root.tap(cancel);
                if(!clicked||root.idSelector.creatingId||root.savedCreationField.text!==""){
                    root.fail("actual New ID cancel clicked="+clicked+" active="+root.idSelector.creatingId
                        +" remainingLength="+root.savedCreationField.text.length+" available="+cancel?.interactive);return
                }
                const field=root.findVisible(root.idDetails.detailEditor,i=>i.placeholder==="LOCAL ID DISPLAY NAME");
                if(!field){root.fail("name field");return}
                root.savedNameField=field;
                if(!root.enterText(field,"X")){root.fail("name edit pointer/key");return}
                root.nameDraft=field.text;
                if(root.nameDraft===root.idDetails.detailEditor.inspectedIdentity.name){root.fail("name draft missing");return}
                root.owner.selectMode(4);
                root.owner.selectMode(5);
                root.phase=7;return;
            }
            if(root.phase===7){
                if(!root.savedNameField.visible)return;
                if(root.savedNameField.text!==root.nameDraft){root.fail("name draft lost on mode switch");return}
                const cancel=root.findVisible(root.idDetails.detailEditor,i=>i.label==="CANCEL"||i.labelText==="CANCEL");
                if(!root.reveal(root.idDetails,cancel,"cpuplusScrollIdManagementPane")){root.fail("name cancel target");return}
                root.phase=70;return;
            }
            if(root.phase===70){
                const cancel=root.findVisible(root.idDetails.detailEditor,i=>i.label==="CANCEL"||i.labelText==="CANCEL");
                if(!root.tap(cancel)){root.fail("name cancel pointer");return}
                if(root.savedNameField.text!==root.idDetails.detailEditor.inspectedIdentity.name){
                    root.fail("name cancel did not restore stored value");return;
                }
                if(JSON.stringify(SocialIdentityStore.document)!==root.snapshotBefore||SocialIdentityStore.pendingDocument){
                    root.fail("unexpected identity write");return;
                }
                root.owner.selectLocalManagementSection("ORGANIZATIONS");
                root.phase=8;return;
            }
            if(root.phase===8){
                const slot=root.slot("cpuLocalArea","selector"),detail=root.slot("cpuLocalArea","details");
                if(!slot||!slot.visible||!detail||!detail.item)return;
                root.localSelector=root.paneFor(slot,"normalizedSearch");
                root.localDetails=root.paneFor(detail,"cancelPendingRelationshipRemoval");
                const search=root.localSelector.searchField;
                if(!root.enterText(search,"Z")||!search.text){root.fail("local search pointer/input");return}
                root.owner.close();
                if(!root.checkClosed()||!root.click()){root.fail("local close/reopen");return}
                root.phase=9;return;
            }
            if(root.phase===9){
                if(!root.owner.visible)return;
                if(!root.localSelector.searchField.text){root.fail("local search lost on reopen");return}
                const p=root.localDetails;
                if(!p.archiveTray||!p.branchLocationEditor||!p.unitLocationEditor||!p.reportingEditor||!p.modifierEditor){
                    root.fail("local owner refs absent");return;
                }
                // Synthetic confirmation state only. No writer or delete is invoked.
                p.archiveTray.confirmationKey="fixture";
                p.branchLocationEditor.confirmationId="fixture";
                p.unitLocationEditor.pendingRemovalId="fixture";
                p.reportingEditor.confirmRemovalId="fixture";
                p.modifierEditor.confirmUnlinkKey="fixture";
                root.owner.selectLocalManagementSection("STRUCTURE");
                root.phase=10;return;
            }
            if(root.phase===10){
                const p=root.localDetails;
                if(root.localSelector.searchField.text!==""||p.archiveTray.confirmationKey!==""
                        ||p.branchLocationEditor.confirmationId!==""||p.unitLocationEditor.pendingRemovalId!==""
                        ||p.reportingEditor.confirmRemovalId!==""||p.modifierEditor.confirmUnlinkKey!==""){
                    root.fail("existing section-change cancel guard");return;
                }
                if(!root.exactAreas("cpuIdArea")||!root.exactAreas("cpuLocalArea")){
                    root.fail("other area trees mounted during navigation");return;
                }
                root.owner.close();
                if(!root.checkClosed())return;
                console.info("CONSOLE_AREA_LIFETIME_PASS actual ID edit/cancel, local search and confirmation state");Qt.exit(0);
            }
        }
    }
}
