import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id: root
    property var owner: null
    property int phase: 0
    property int ticks: 0
    property bool stress: false
    property bool waitingCapture:false
    Timer { id:captureDelay;interval:750;repeat:false;onTriggered:{root.waitingCapture=false;root.stress=true;} }
    property int churn: 0
    property double previous: 0
    property double maxGap: 0
    Timer {
        interval: 100; repeat: true; running: root.stress
        onTriggered: {
            const now=Date.now()
            if(root.previous)root.maxGap=Math.max(root.maxGap,now-root.previous)
            root.previous=now
            if(root.churn===24) {
                root.stress=false
                root.owner.menuOpen=false
                root.phase=15
                return
            }
            root.churn++
            const start=Date.now()
            root.owner.menuOpen=(root.churn%4!==0)
            const opened=Date.now()
            root.owner.selectedModeIndex=root.churn%7
            const modeDone=Date.now()
            root.owner.systemSubMode=root.churn%3===0?"MEMORY":"ALL"
            const subDone=Date.now()
            console.info("CPU_MODE_STEP "+root.churn+" open="+(opened-start)+" mode="+(modeDone-opened)+" sub="+(subDone-modeDone))
            telemetry.systemRows=[{id:"system:cpu",category:"CPU",usage:root.churn%100}]
            telemetry.history=Array.from({length:128},(_,i)=>({outcome:"success",gapBefore:false,values:{cpuPercent:(i+root.churn)%100}}))
            telemetry.refreshed()
        }
    }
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
        property var explicitTicket:null
        readonly property bool canExplicitReadback: !loading&&!monitorSettlement&&!explicitTicket
        signal explicitReadbackSettled(var ticket,bool ok)
        function requestExplicitReadback(ticket){if(!ticket||!canExplicitReadback)return false;explicitTicket=ticket;refreshCalls++;return true;}
        function finishExplicit(ok){const ticket=explicitTicket;explicitTicket=null;explicitReadbackSettled(ticket,ok)}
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
    // Actual exclusive top dock on disposable headless output. Its gray
    // rectangle allows the capture to verify the layer surface placement.
    PanelWindow {
        id:fixtureDock
        screen:Quickshell.screens[0]
        anchors.top:true;anchors.left:true;anchors.right:true
        implicitHeight:70;exclusiveZone:70;visible:true;color:"#28313a"
    }
    Component { id: cpu; CpuPlusW { screen: Quickshell.screens[0]; launcherOutput:Quickshell.screens[0]; dockTopReservation:70; rcaTopReservation:70; systemTelemetry: telemetry; fanControl: null } }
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
        const divider=find(canvas,"managedDividerDecoration")?.parent;
        const row=find(canvas,"cpuPlusModeButtons");
        const close=find(canvas,"managedHeaderClose"),reload=find(canvas,"managedHeaderReload");
        if(!divider||!row||!close||!reload)return false;
        const railStart=row.mapToItem(canvas,0,0).y;
        const railRight=row.mapToItem(canvas,row.width,0).x;
        const closeLeft=close.mapToItem(canvas,0,0).x;
        const closeBottom=close.mapToItem(canvas,0,close.height).y;
        const frameTop=row.parent.mapToItem(canvas,0,0).y;
        const railEdge=row.parent.mapToItem(canvas,row.parent.width,0).x;
        const dividerBottom=divider.mapToItem(canvas,0,divider.height).y;
        console.info("FLUOROSCOPE_BOTTOM "+JSON.stringify({instrumentY:origin.y,paintedBottom:origin.y+f.paintedBottom,designBottom:origin.y+f.height,closeBottom:closeBottom,frameTop:frameTop,dividerBottom:dividerBottom,navTop:railStart,navRight:railRight,railEdge:railEdge,seatLeft:origin.x,marginTop:owner.margins.top}));
        const seatLeft=seat.mapToItem(canvas,0,0).x;
        return seat.objectName==="cpuHeaderFluoroscopeSeat"&&header.height===34&&slot.height===34
            && !reload.visible && f.width===186&&f.height===100
            && origin.x>owner.width/2 && origin.y>=0 && origin.y<frameTop
            && Math.abs(origin.y+f.paintedBottom-closeBottom)<.01
            && Math.abs(railStart-dividerBottom-10)<1 && Math.abs(railEdge-railRight-8)<1
            && origin.y+f.paintedBottom<dividerBottom && origin.x+f.width<closeLeft
            && Math.abs(origin.x-seatLeft)<1 && Qt.colorEqual(divider.color,"#55CFCA");
    }
    function check(ok,why) {
        if(!ok){ console.error("CPU_FLUOROSCOPE_FAIL "+why); Qt.callLater(()=>Qt.exit(1)) }
        return ok
    }
    Timer {
        interval: 350; running: !root.stress; repeat: true
        onTriggered: {
            if(root.waitingCapture)return
            if(++root.ticks>60){root.check(false,"timeout");return}
            if(root.phase===15) {
                const memory=root.find(root.owner.contentItem,"cpuplusMemoryActuatorLoader")
                const diag=root.find(root.owner.contentItem,"cpuplusResourceDiagnosticsLoader")
                if(!root.check(memory && diag && !memory.active && !diag.active && !memory.item && !diag.item,"closed owner cancels or releases both panes"))return
                root.owner.selectedModeIndex=3
                root.owner.systemSubMode="ALL"
                root.owner.menuOpen=true
                root.phase=16
                return
            }
            if(root.phase===16) {
                const diag=root.find(root.owner.contentItem,"cpuplusResourceDiagnosticsLoader")
                if(!diag || diag.status!==1)return
                if(!root.check(diag.item && diag.visible,"resource diagnostics reopened ready"))return
                root.owner.systemSubMode="MEMORY"
                root.phase=17
                return
            }
            if(root.phase===17) {
                const memory=root.find(root.owner.contentItem,"cpuplusMemoryActuatorLoader")
                const diag=root.find(root.owner.contentItem,"cpuplusResourceDiagnosticsLoader")
                if(!memory || memory.status!==1)return
                if(!root.check(memory.item && memory.visible && !diag.item && root.owner.activeMemoryPane===memory.item,"memory ready, departed resource released"))return
                // Verify screen-edge clamp independently from the real dock.
                fixtureDock.visible=false
                root.owner.rcaTopReservation=0
                root.owner.dockTopReservation=0
                root.phase=18;return
            }
            if(root.phase===18) {
                const f=root.find(root.owner.contentItem,"cpuPlusFluoroscope")
                if(!root.check(root.checkSeat(f)&&root.owner.margins.top===0,"dockless physical screen-edge clamped without clipping"))return
                console.info("CPU_FLUOROSCOPE_NATIVE_PASS churn="+root.churn+" maxGapMs="+root.maxGap)
                Qt.callLater(()=>Qt.exit(0));return
            }
            if (root.phase===5) { root.owner.menuOpen=true; root.phase++; return }
            if (!root.owner || !root.owner.visible) return
            const f=root.find(root.owner.contentItem,"cpuPlusFluoroscope")
            if(!f || !f.visible) return
            if(root.phase===10 && !root.owner.activeMemoryPane)return
            switch(root.phase++) {
            case 0:
                if(!root.check(root.checkSeat(f) && f.width===186 && f.height===100 && f.railText==="CPU // 37%" && !f.canTrace &&
                    !f.diagnosticEnabled && !f.refreshEnabled && telemetry.configureCalls===0 &&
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
                if(!root.check(telemetry.refreshCalls===1&&f.refreshLifecycle.phase==="running"&&!f.refreshEnabled&&root.find(f,"fluoroscopeRefreshLifecycleArtwork"),"one exact existing refresh; running cuff, no duplicate"))return
                telemetry.finishExplicit(true)
                if(!root.check(f.refreshLifecycle.phase==="success","verified explicit completion"))return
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
                if(Quickshell.env("PA_MANIFEST_OUT")) {
                    root.waitingCapture=true
                    console.info("FLUOROSCOPE_CAPTURE_READY")
                    captureDelay.start()
                }else root.stress=true
                break
            }
        }
    }
}
