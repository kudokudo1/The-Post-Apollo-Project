import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import "widgets"
import "components"
import qs.services.storage
import qs.services.time
ShellRoot {
    id: root
    property var owner
    property int phase:0
    property int ticks:0
    TestEvent { id: pointer }
    Process {
        id: capture
        onExited:function(code,status) { if(code!==0||status!==0) root.fail("isolated screenshot");else root.phase=12 }
    }
    property var vol: ({id:"aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee",mount:"/var",mountId:71,devices:["nvme0n1"],state:"available",usedBytes:12878659584,allocatedBytes:13421772800,unallocatedBytes:1048576,physicalTotalBytes:497330159616})
    function row(id, metadata) {
        return {_systemRecord:true,id:id,name:id,label:id,category:"STORAGE",usage:80.95,
            metric:"80.95% USED",secondary:"354 / 464 GiB",detail:"FREE 84 GiB",role:"FILESYSTEM CAPACITY",filesystemMetadata:metadata,
            contributors:[],contributorsObserved:false,canReboot:false}
    }
    QtObject {
        id: telemetry
        property var thermalRows:[]
        property var fanRows:[]
        property var systemRows:[root.row("system:rootfs",[root.vol]),root.row("system:disk:nvme0n1",[root.vol]),root.row("system:disk:sdb",[])]
        property var psuSystemRow:null
        property var monitorSettlement:({})
        property bool loading:true
        property int detailPublishedAttempt:0
        property var acquisitionAccounting:({attempts:0})
        property var observationHistoryBank:null
        property var trendRows:[]
        signal refreshed()
        property int refreshes:0
        function refresh() { refreshes++ }
        function configureObservationHistory(){return false}
        function selectObservationTrend(){return false}
        function readObservationTrend(){return []}
        function readObservationHistory(){return []}
    }
    PanelWindow { screen:Quickshell.screens[0]; anchors.top:true;anchors.left:true;anchors.right:true;implicitHeight:70;exclusiveZone:70;visible:true;color:"#28313a" }
    Component { id:cpu; CpuPlusW { screen:Quickshell.screens[0];launcherOutput:Quickshell.screens[0];dockTopReservation:70;rcaTopReservation:70;systemTelemetry:telemetry;fanControl:null } }
    Component.onCompleted: { owner=cpu.createObject(root); owner.menuOpen=true; owner.selectedModeIndex=3; owner.systemSubMode="STORAGE" }
    function find(item,name) {
        if (!item) return null
        if (item.objectName===name && item.visible) return item
        for(const child of item.children||[]){const hit=find(child,name); if(hit)return hit}
        return null
    }
    function fail(reason) { console.error("STORAGE_RECLAIM_FAIL "+reason); Qt.exit(1) }
    Timer {
        interval:350; repeat:true;running:true
        onTriggered:{
            if (++root.ticks>60) {root.fail("timeout phase="+root.phase);return}
            const left=root.find(root.owner.contentItem,"systemFilesystemMetadata")
            const section=root.find(root.owner.contentItem,"cpuplusStorageCapacityControls")
            const diag=root.find(root.owner.contentItem,"cpuplusStorageMode-DIAG")
            const cap=root.find(root.owner.contentItem,"cpuplusStorageMode-CAP")
            if(root.phase===10) {
                if(!cap||!root.find(root.owner.contentItem,"cpuplusResourceDiagnosticsPane"))return
                if(!pointer.mouseClick(cap,cap.width/2,cap.height/2,Qt.LeftButton,Qt.NoModifier,0)){root.fail("CAP return");return}
                root.phase=14
                return
            }
            if(!section||!left||!cap||!diag)return
            const rightX=section.mapToItem(root.owner.contentItem,0,0).x
            const leftEnd=left.mapToItem(root.owner.contentItem,left.width,0).x
            if(rightX<leftEnd){root.fail("reclaim not at right of metadata");return}
            if(!root.find(left,"systemFilesystemMetadataValue"))return
            if(root.find(left,"systemFilesystemMetadataBar")){root.fail("left duplicate meter");return}
            if(root.phase===0) {
                root.owner.sizeTick=0
                root.phase=8;return
            }
            if(root.phase===8) {
                if(section.width<100||cap.width<10||diag.width<10){root.fail("compact rail");return}
                root.owner.sizeTick=67
                root.phase=9;return
            }
            if(root.phase===9) {
                if(section.width<100||cap.width<10||diag.width<10){root.fail("wide rail");return}
                root.owner.sizeTick=33
                if(!pointer.mouseClick(diag,diag.width/2,diag.height/2,Qt.LeftButton,Qt.NoModifier,0)){root.fail("DIAG click");return}
                root.phase=10;return
            }

            const pinned=root.find(section,"cpuplusStoragePinned")
            const footer=root.find(section,"cpuplusStorageCapBottomRail")
            const body=root.find(section,"cpuplusStorageCapacityBody")
            const target=root.find(section,"cpuplusStorageCap-TARGET")
            const actions=root.find(section,"cpuplusStorageCap-ACTIONS")
            const details=root.find(section,"cpuplusStorageCap-DETAILS")
            if(!pinned||!footer||!body||!target||!actions||!details)return
            if(pinned.y+pinned.height>=body.y||body.y+body.height>footer.y||footer.y+footer.height>section.height){root.fail("pinned capacity header and footer geometry");return}
            function select(item){return pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0)}
            if(root.phase===14){
                const meta=root.find(section,"systemFilesystemMetadataBar"), mf=root.find(section,"systemFilesystemMetadataBarFill")
                const phys=root.find(section,"cpuplusStorageUnallocatedBar"), pf=root.find(section,"cpuplusStorageUnallocatedBarFill")
                if(!meta||!mf||!phys||!pf)return
                if(Math.abs(mf.width-(meta.width-6)*root.vol.usedBytes/root.vol.allocatedBytes)>.01
                   ||Math.abs(pf.width-(phys.width-6)*root.vol.unallocatedBytes/root.vol.physicalTotalBytes)>.01){root.fail("exact independent metadata / physical bar denominators");return}
                if(!root.find(section,"cpuplusStorageTargetBody")||!select(details)){root.fail("actual TARGET and DETAILS pointer");return}
                root.phase=15;return
            }
            if(root.phase===15){
                if(!root.find(section,"cpuplusStorageDetailsBody")||!select(target)){root.fail("actual DETAILS and TARGET pointer");return}
                root.phase=16;return
            }
            if(root.phase===16){
                if(!root.find(section,"cpuplusStorageTargetBody")||!select(actions)){root.fail("actual ACTIONS pointer");return}
                root.phase=11;return
            }
            const bar=root.find(section,"systemFilesystemMetadataBar")
            const val=root.find(section,"systemFilesystemMetadataValue")
            const raw=root.find(section,"systemFilesystemUnallocated")
            const button=root.find(section,"filesystemReclaimButton")
            const state=root.find(section,"filesystemReclaimState")
            if(!button||!state)return
            if(root.phase===11){
                if(!StorageReclaim.checked)return
                if(StorageReclaim.ready||button.available||!state.plainValue.includes("NOT INSTALLED")){root.fail("uninstalled helper must stay unavailable");return}
                // Capture the true absent-helper view before permitting the
                // synthetic ready state. Optional compositor screenshot is
                // only used on the disposable runner's private Wayland socket.
                if (Quickshell.env("PA_CAPTURE_GRIM")==="1") {
                    root.phase=13
                    capture.exec(["/usr/bin/grim",Quickshell.env("PA_MANIFEST_OUT")+"/storage-management.png"])
                } else {
                    root.phase=13
                    if (!section.grabToImage(result=>{result.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/storage-management.png");root.phase=12})) {root.fail("right pane screenshot");return}
                }
            } else if(root.phase===13) { return
            } else if(root.phase===12) {
                // The test never invokes the real agent or pkexec. Model a
                // reviewed trusted helper being installed only in this fixture.
                StorageReclaim.ready=true
                root.phase=1
            } else if(root.phase===1){
                if(!button.available||!pointer.mouseClick(button,button.width/2,button.height/2,Qt.LeftButton,Qt.NoModifier,0)||!StorageReclaim.armedKey||StorageReclaim.busy){root.fail("first native click only arms");return}
                root.phase=2
            } else if(root.phase===2){
                const cancel=root.find(section,"filesystemReclaimCancel")
                if(!cancel||!pointer.mouseClick(cancel,cancel.width/2,cancel.height/2,Qt.LeftButton,Qt.NoModifier,0)||StorageReclaim.armedKey){root.fail("cancel actual pointer");return}
                root.phase=3
            } else if(root.phase===3){
                if(!pointer.mouseClick(button,button.width/2,button.height/2,Qt.LeftButton,Qt.NoModifier,0)||!StorageReclaim.armedKey){root.fail("arm again");return}
                root.owner.selectMonitorRow(1)
                root.phase=4
            } else if(root.phase===4){
                if(StorageReclaim.armedKey){root.fail("navigation must disarm");return}
                const identity=root.find(root.owner.contentItem,"cpuPlusSystemIdentityTab")
                if(!identity){root.fail("physical disk hardware ID missing");return}
                const cp=cap.mapToItem(root.owner.contentItem,0,0), dp=diag.mapToItem(root.owner.contentItem,diag.width,diag.height), ip=identity.mapToItem(root.owner.contentItem,0,0), ie=identity.mapToItem(root.owner.contentItem,identity.width,identity.height)
                if(cp.y<ie.y && dp.y>ip.y && cp.x<ie.x && dp.x>ip.x){root.fail("storage rail overlaps hardware ID");return}
                if(!button.available||!pointer.mouseClick(button,button.width/2,button.height/2,Qt.LeftButton,Qt.NoModifier,0)){root.fail("arm selected physical row");return}
                root.phase=5
            } else if(root.phase===5){
                // Auth agent is intentionally not mounted in this isolated
                // shell. Confirm enters the shared queue without execution.
                if(!pointer.mouseClick(button,button.width/2,button.height/2,Qt.LeftButton,Qt.NoModifier,0)||!StorageReclaim.waiting||!StorageReclaim.busy||!TimeSettings.externalSystemAuthBusy||StorageReclaim.targetMountId!==71){root.fail("second click exact auth queue");return}
                StorageReclaim.cancelWaiting("FIXTURE CANCELLED")
                if(StorageReclaim.busy||TimeSettings.externalSystemAuthBusy){root.fail("auth cancellation release");return}
                root.phase=6
            } else if(root.phase===6){
                // Exercise exact completion receipt and normal refresh,
                // without a real privileged helper.
                const count=telemetry.refreshes
                StorageReclaim.targetFsid=root.vol.id
                StorageReclaim.targetMountId=71
                StorageReclaim.output=JSON.stringify({version:2,state:"completed",fsid:root.vol.id,mountId:71,beforeBytes:1048576,afterBytes:1073741824,deltaBytes:1072693248,capacityOutcome:"gained",dataUsedBytes:32768,expectedGroups:1,consideredGroups:1,completedGroups:1})
                StorageReclaim.outputDone=true;StorageReclaim.exitDone=true;StorageReclaim.exitCode=0
                StorageReclaim.finish()
                if(!StorageReclaim.feedback.includes("1 MiB → 1 GiB")||StorageReclaim.capacityOutcome!=="gained"||!StorageReclaim.feedback.includes("GAINED")||telemetry.refreshes<=count){root.fail("readback refresh");return}
                StorageReclaim.output=JSON.stringify({version:2,state:"completed",fsid:root.vol.id,mountId:71,beforeBytes:8027897856,afterBytes:7163871232,deltaBytes:-864026624,capacityOutcome:"decreased",dataUsedBytes:32768,expectedGroups:1,consideredGroups:3,completedGroups:1})
                StorageReclaim.finish()
                if(StorageReclaim.capacityOutcome!=="decreased"||!StorageReclaim.feedback.includes("DECREASED -824 MiB")||!StorageReclaim.feedback.includes("NO AUTOMATIC RETRY")||!Qt.colorEqual(state.color,Colors.red)){root.fail("negative delta warning");return}
                StorageReclaim.output=JSON.stringify({version:2,state:"completed",fsid:root.vol.id,mountId:71,beforeBytes:7163871232,afterBytes:7163871232,deltaBytes:0,capacityOutcome:"no-change",dataUsedBytes:32768,expectedGroups:0,consideredGroups:3,completedGroups:0})
                StorageReclaim.finish()
                if(StorageReclaim.capacityOutcome!=="no-change"||!StorageReclaim.feedback.includes("NO UNALLOCATED SPACE GAINED")){root.fail("zero delta not a gain");return}
                StorageReclaim.output=JSON.stringify({version:2,state:"completed",fsid:root.vol.id,mountId:71,beforeBytes:1,afterBytes:2,deltaBytes:-1,capacityOutcome:"decreased",dataUsedBytes:1,expectedGroups:1,consideredGroups:1,completedGroups:1})
                StorageReclaim.finish()
                if(!StorageReclaim.feedback.includes("NOT VERIFIED")){root.fail("forged delta receipt");return}
                StorageReclaim.output=JSON.stringify({version:2,state:"completed",fsid:root.vol.id,mountId:72,beforeBytes:1,afterBytes:2,deltaBytes:1,capacityOutcome:"gained",dataUsedBytes:1,expectedGroups:1,consideredGroups:1,completedGroups:1})
                StorageReclaim.finish()
                if(!StorageReclaim.feedback.includes("NOT VERIFIED")){root.fail("stale receipt rejection");return}
                StorageReclaim.output=JSON.stringify({version:2,state:"empty-data-pool",dataUsedBytes:0,unallocatedBytes:8027897856})
                StorageReclaim.exitCode=1
                StorageReclaim.finish()
                if(StorageReclaim.capacityOutcome!=="refused"||!StorageReclaim.feedback.includes("NOT STARTED")){root.fail("zero data preflight refusal");return}
                section.grabToImage(result=>result.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/reclaim.png"))
                root.phase=7
            } else {
                console.info("STORAGE_RECLAIM_NATIVE_PASS")
                Qt.exit(0)
            }
        }
    }
}
