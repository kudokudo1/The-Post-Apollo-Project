import QtQuick
import QtTest
import Quickshell
import "widgets"
import "components"
ShellRoot {
    id: root
    property var owner
    property int phase:0
    property int ticks:0
    property var vol: ({id:"fixture",mount:"/var",devices:["nvme0n1"],state:"available",usedBytes:12878659584,allocatedBytes:13421772800,unallocatedBytes:1048576})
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
        function refresh() {}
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
    function fail(reason) { console.error("STORAGE_METADATA_FAIL "+reason); Qt.exit(1) }
    Timer {
        interval:350; repeat:true;running:true
        onTriggered:{
            if (++root.ticks>60) {root.fail("timeout phase="+root.phase);return}
            const section=root.find(root.owner.contentItem,"systemFilesystemMetadata")
            if(!section)return
            const bar=root.find(section,"systemFilesystemMetadataBar")
            const val=root.find(section,"systemFilesystemMetadataValue")
            const raw=root.find(section,"systemFilesystemUnallocated")
            if(root.phase===0){
                if(!bar||!val||!raw||bar.width<40)return
                if(Math.abs(bar.fraction-.959534912109375)>.000001 || val.plainValue!=="11.99 GiB / 12.50 GiB USED" || raw.plainValue!=="DEVICE UNALLOCATED // 1 MiB") { root.fail("incorrect actual values "+bar.fraction+" "+val.plainValue+" "+raw.plainValue);return }
                const fill=root.find(bar,"systemFilesystemMetadataFill")
                if(!fill || Math.abs(fill.width-bar.interiorWidth*bar.fraction)>0.1 || fill.x!==3 || fill.y!==3 || !Qt.colorEqual(fill.color,Colors.red)) {root.fail("inset/pressure color");return}
                section.grabToImage(result=>result.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/metadata.png"))
                console.info("STORAGE_METADATA_GEOMETRY "+JSON.stringify({width:bar.width,height:bar.height,inset:fill.x,fillWidth:fill.width,bounds:section.height}))
                root.phase=1
            } else if(root.phase===1) {
                const noFree=Object.assign({},root.vol,{unallocatedBytes:0})
                telemetry.systemRows=[root.row("system:rootfs",[noFree]),root.row("system:disk:nvme0n1",[root.vol]),root.row("system:disk:sdb",[])]
                root.phase=5
            } else if(root.phase===5){
                if(!raw||raw.plainValue!=="DEVICE UNALLOCATED // 0 B"){root.fail("actual zero unallocated");return}
                root.owner.selectMonitorRow(1)
                root.phase=2
            } else if(root.phase===2){
                if(!bar||!raw||raw.plainValue!=="DEVICE UNALLOCATED // 1 MiB"){root.fail("physical volume");return}
                root.owner.selectMonitorRow(2)
                root.phase=3
            } else if(root.phase===3) {
                if(bar||section.volumes.length!==0){root.fail("unrelated disk shows false meter");return}
                const broken={id:"fixture",mount:"/var",state:"unavailable",usedBytes:null,allocatedBytes:null,unallocatedBytes:null}
                telemetry.systemRows=[root.row("system:rootfs",[broken]),root.row("system:disk:nvme0n1",[root.vol]),root.row("system:disk:sdb",[])]
                root.owner.selectMonitorRow(0)
                root.phase=4
            } else if(root.phase===4) {
                if(bar||!raw||raw.plainValue!=="DEVICE UNALLOCATED // UNAVAILABLE"||!val||val.plainValue!=="UNAVAILABLE"){root.fail("unavailable is not zero");return}
                console.info("STORAGE_METADATA_NATIVE_PASS")
                Qt.exit(0)
            }
        }
    }
}
