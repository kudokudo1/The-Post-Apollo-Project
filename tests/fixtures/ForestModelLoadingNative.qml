import QtQuick
import QtQuick.Window
import QtTest
import Quickshell
import "components" as C
import "widgets/forest/ui2" as UI
import "services/forest/ForestModelLoadingPolicy.js" as Policy

// Actual compact model workspace/header and managed WidgetChrome rescan
// control, sharing two inert synthetic read-only receipt projections. No
// models are loaded, no provider is contacted, no preference is written.
ShellRoot {
    id:h
    property int stage:0
    property int ticks:0
    property int calls:0
    QtObject { id:inventory;property string status:"NOT_CHECKED";property bool scanning:false }
    QtObject { id:residency;property string status:"NOT_CHECKED";property bool scanning:false }
    function start() {
        if(inventory.scanning||residency.scanning)return false;
        calls++;
        inventory.scanning=true;inventory.status="CHECKING";
        residency.scanning=true;residency.status="CHECKING";
        return true;
    }
    Window {
        visible:true;width:520;height:500
        C.WidgetChrome {
            id:chrome;x:0;y:0;width:500;height:80
            widgetName:"FOREST"
            reloadSupported:true
            reloadLoadingArtwork:true
            reloadLoadingPhase:Policy.phase(inventory,residency)
            reloadLoadingProgress:Policy.progress(inventory,residency)
            reloadAvailable:!inventory.scanning&&!residency.scanning
            onReloadRequested:h.start()
        }
        UI.CherrySettingsPanel {
            id:panel;x:0;y:100;width:500;height:370
            modelMenuVisible:true;generalSettingsVisible:false
            modelScanAvailable:!inventory.scanning&&!residency.scanning
            modelEvidence:({inventoryStatus:inventory.status,inventoryScanning:inventory.scanning,models:[],
                residencyStatus:residency.status,residencyScanning:residency.scanning,lastObservedLocalTime:"",records:[],residentModels:[],lastScannedModel:"",lastModelScanResult:""})
            onModelScanRequested:name=>{if(name==="")h.start()}
        }
        C.ReloadButton {id:ordinary;x:475;y:460;width:32;height:30}
    }
    TestEvent{id:pointer}
    function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children??[]){const r=find(c,n);if(r)return r;}return null;}
    function check(ok,msg){if(!ok){console.error("FOREST_MODEL_LOADING_FAIL",stage,msg,calls);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(i){return pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function leave(i){pointer.mouseMove(i,-10,-10,40,Qt.NoButton,Qt.NoModifier)}
    Timer{interval:300;repeat:true;running:true;onTriggered:{
        if(++h.ticks>100){h.check(false,"timeout");stop();return;}
        const key=h.find(panel,"forestModelScanAll"),art=h.find(key,"loadingOuroborosArtwork"),
              header=h.find(chrome,"managedHeaderReload"),headArt=h.find(header,"managedReloadLoadingArtwork");
        if(!key||!art||!header||!headArt)return;
        switch(h.stage){
        case 0:
            if(!h.check(key.available&&key.label==="SCAN ALL"&&art.phase==="idle"&&art.filledTailCount===0
                &&headArt.phase==="idle"&&ordinary.showLabel&&!h.find(ordinary,"managedReloadLoadingArtwork"),"initial shared idle and generic reload unchanged"))return;
            if(!h.check(h.find(key,"loadingRenderedCaption").visible,"actual compact Scan All caption remains readable"))return;
            pointer.mouseMove(key,key.width/2,key.height/2,40,Qt.NoButton,Qt.NoModifier);
            if(!h.check(key.hovered&&Qt.colorEqual(art.activeInk,C.Colors.orange),"menu canonical hover"))return;
            if(!h.check(h.click(key)&&h.calls===1&&art.phase==="running"&&headArt.phase==="running"&&art.filledTailCount===0&&!key.available&&!header.available,"exact admitted scan, both surfaces lock and rotate"))return;
            h.click(key);h.click(header);
            if(!h.check(h.calls===1,"busy repeated clicks rejected"))return;
            h.stage++;break;
        case 1:
            inventory.status="REACHABLE";inventory.scanning=false;
            if(!h.check(art.phase==="running"&&headArt.phase==="running"&&art.filledTailCount===3&&headArt.filledTailCount===3,
                 "one real receipt of two, no completion"))return;
            h.stage++;break;
        case 2:
            residency.status="UNAVAILABLE";residency.scanning=false;
            h.leave(key);
            if(!h.check(art.phase==="failure"&&headArt.phase==="failure"&&art.filledTailCount===3&&headArt.filledTailCount===3
                 &&!art.animationActive&&!headArt.animationActive&&Qt.colorEqual(art.activeInk,C.Colors.red),"partial failed paired read freezes red"))return;
            if(!h.check(h.click(key)&&h.calls===2&&art.phase==="running"&&art.filledTailCount===0,"same menu retries exact read"))return;
            h.stage++;break;
        case 3:
            residency.status="OBSERVED";residency.scanning=false;
            if(!h.check(art.phase==="running"&&art.filledTailCount===3,"other receipt alone still partial"))return;
            inventory.status="REACHABLE";inventory.scanning=false;
            if(!h.check(art.phase==="success"&&headArt.phase==="success"&&art.filledTailCount===6&&headArt.filledTailCount===6
                &&art.rotationAngle===0&&headArt.rotationAngle===0,"only both accepted receipts fill"))return;
            h.stage++;break;
        case 4:
            if(!h.check(h.click(header)&&h.calls===3&&art.filledTailCount===0&&headArt.phase==="running","existing managed rescan route uses same operation"))return;
            panel.visible=false;chrome.visible=false;h.stage++;break;
        case 5:
            if(!h.check(!art.animationActive&&!headArt.animationActive&&art.rotationAngle===0&&headArt.rotationAngle===0,"hidden owner has no animation"))return;
            inventory.status="REACHABLE";inventory.scanning=false;residency.status="STALE";residency.scanning=false;
            panel.visible=true;chrome.visible=true;
            if(!h.check(art.phase==="idle"&&headArt.phase==="idle"&&art.filledTailCount===0,"expired residency cannot complete a fresh paired read"))return;
            console.info("FOREST_MODEL_LOADING_NATIVE_PASS");Qt.callLater(()=>Qt.exit(0));stop();break;
        }
    }}
}
