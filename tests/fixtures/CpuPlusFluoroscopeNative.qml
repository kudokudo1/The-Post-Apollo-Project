import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id: root
    property var owner: null
    property int phase: 0
    property int ticks: 0
    TestEvent { id: pointer }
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
    Component { id: cpu; CpuPlusW { screen: Quickshell.screens[0]; systemTelemetry: telemetry; fanControl: null } }
    Component.onCompleted: {
        owner = cpu.createObject(root)
        owner.menuOpen = true
    }
    function find(item,name) {
        if (!item) return null
        if(item.objectName === name) return item
        for (const child of (item.children || [])) {
            const result=find(child,name)
            if(result) return result
        }
        return null
    }
    function check(ok,why) {
        if(!ok){ console.error("CPU_FLUOROSCOPE_FAIL "+why); Qt.callLater(()=>Qt.exit(1)) }
        return ok
    }
    Timer {
        interval: 350; running: true; repeat: true
        onTriggered: {
            if(++root.ticks>30){root.check(false,"timeout");return}
            if (root.phase===5) { root.owner.menuOpen=true; root.phase++; return }
            if (!root.owner || !root.owner.visible) return
            const f=root.find(root.owner.contentItem,"cpuPlusFluoroscope")
            if(!f || !f.visible) return
            switch(root.phase++) {
            case 0:
                if(!root.check(f.width===186 && f.height===100 && f.railText==="CPU // 37%" && !f.canTrace &&
                    !f.diagnosticEnabled && f.refreshEnabled && telemetry.configureCalls===0 &&
                    telemetry.refreshCalls===0,"mounted CPU, busy history owner remains untouched")) return
                telemetry.loading=false; telemetry.refreshed(); telemetry.monitorSettlement=null
                break
            case 1:
                if(!root.check(telemetry.configureCalls===1 && telemetry.refreshCalls===0,"idle activation, no acquisition")) return
                telemetry.history=[{outcome:"success",gapBefore:false,values:{cpuPercent:25}},{outcome:"success",gapBefore:false,values:{cpuPercent:37}}]
                telemetry.refreshed()
                break
            case 2:
                if(!root.check(f.canTrace && f.sweepPhase>0 && f.signalPoints.length===2,"actual existing owner trace"))return
                const right=root.find(f,"fluoroscopeRefreshCuff")
                if(!root.check(pointer.mouseClick(right,right.width/2,right.height/2,Qt.LeftButton,Qt.NoModifier,0),"refresh cuff click"))return
                break
            case 3:
                if(!root.check(telemetry.refreshCalls===1,"one existing refresh"))return
                root.owner.internetHealthObservation={localLinkAvailable:true,lastSampleMs:root.owner.internetStatusClockMs-1,reachability:"reachable"}
                root.owner.selectedModeIndex=6
                break
            case 4:
                if(!root.check(f.railText==="NET // ONLINE" && !f.canTrace && f.sweepPhase===0 && !f.diagnosticEnabled,"network clears CPU trace "+[f.railText,f.canTrace,f.sweepPhase,f.diagnosticEnabled]))return
                root.owner.menuOpen=false
                break
            case 5:
                root.owner.menuOpen=true
                break
            case 6:
                if(!root.check(telemetry.configureCalls===1 && telemetry.observationHistoryBank.capacity===128,"single bounded session recorder retained"))return
                console.info("CPU_FLUOROSCOPE_NATIVE_PASS")
                Qt.callLater(()=>Qt.exit(0))
                break
            }
        }
    }
}
