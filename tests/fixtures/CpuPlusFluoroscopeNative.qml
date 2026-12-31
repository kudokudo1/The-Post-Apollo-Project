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
    function checkSeat(f) {
        const seat=find(owner.contentItem,"cpuHeaderFluoroscopeSeat"), slot=seat?.parent, header=slot?.parent;
        if(!seat||!slot||!header)return false;
        const canvas=owner.contentItem, origin=f.mapToItem(canvas,0,0);
        const dividerLeft=find(canvas,"cpuHeaderDividerBeforeInstrument");
        const dividerRight=find(canvas,"cpuHeaderDividerAfterInstrument");
        const row=find(canvas,"cpuPlusModeButtons");
        const close=find(canvas,"managedHeaderClose"),reload=find(canvas,"managedHeaderReload");
        if(!dividerLeft||!dividerRight||!row||!close||!reload)return false;
        const railStart=row.mapToItem(canvas,0,0).y;
        const closeLeft=close.mapToItem(canvas,0,0).x;
        const dividerEnd=dividerLeft.mapToItem(canvas,dividerLeft.width,0).x;
        const dividerStart=dividerRight.mapToItem(canvas,0,0).x;
        return seat.objectName==="cpuHeaderFluoroscopeSeat"&&header.height===34&&slot.height===34
            && !reload.visible && f.width===186&&f.height===100
            && origin.x>owner.width/2 && origin.y+f.height<=railStart
            && origin.x+f.width<closeLeft && Math.abs(origin.x-dividerEnd)<1
            &&Math.abs(origin.x+f.width-dividerStart)<1;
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
                if(!root.check(root.checkSeat(f) && f.width===186 && f.height===100 && f.railText==="CPU // 37%" && !f.canTrace &&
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
                telemetry.thermalRows=[{id:"thermal:fixture",sensorKind:"temperature",_thermalRecord:true,tempC:42,tempAvailable:true}]
                root.owner.selectedModeIndex=2
                break
            case 7:
                if(!root.check(f.railText==="TEMP // 42.0°C" && f.calibrationText==="NO HISTORY" && telemetry.trendKind==="temperature" && !f.canTrace,"thermal exact selected cold start "+[f.railText,f.calibrationText,telemetry.trendKind]))return
                telemetry.trendRows=[{atMs:1000,outcome:"success",value:10},{atMs:2000,outcome:"success",value:70},{atMs:3000,outcome:"success",value:42}]
                telemetry.refreshed()
                break
            case 8:
                if(!root.check(f.canTrace && f.signalPoints.length===3 && f.signalPoints[1].y<f.signalPoints[0].y && f.calibrationText==="0–100°C // 2s","actual calibrated thermal"))return
                root.owner.selectedModeIndex=3
                break
            case 9:
                if(!root.check(f.semanticColor.toString()==="#dcf3fa" && f.signalColor.toString()==="#ed981a" && telemetry.trendKind==="" && f.railText==="CPU // 37%","neutral whole system, actual CPU subject "+[f.semanticColor,f.signalColor,f.railText]))return
                root.owner.systemSubMode="MEMORY"
                break
            case 10:
                if(!root.check(f.diagnosticEnabled && root.owner.activeMemoryPane && !f.diagnosticsOpen,"memory diagnostics cuff enabled"))return
                const left=root.find(f,"fluoroscopeDiagnosticsCuff")
                if(!root.check(pointer.mouseClick(left,left.width/2,left.height/2,Qt.LeftButton,Qt.NoModifier,0),"diagnostic cuff click"))return
                break
            case 11:
                if(!root.check(f.diagnosticsOpen && root.owner.activeMemoryPane.scanDiagnosticsOpen,"actual existing memory diagnostics toggle"))return
                root.owner.sizeTick=0
                break
            case 12:
                if(!root.check(root.checkSeat(f),"actual compact header seat"))return
                root.owner.sizeTick=67
                break
            case 13:
                if(!root.check(root.checkSeat(f),"actual wide header seat"))return
                root.owner.sizeTick=33
                break
            case 14:
                if(!root.check(root.checkSeat(f),"restored default header seat"))return
                console.info("CPU_FLUOROSCOPE_NATIVE_PASS")
                Qt.callLater(()=>Qt.exit(0))
                break
            }
        }
    }
}
