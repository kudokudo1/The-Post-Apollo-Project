import QtQuick
import QtQuick.Window
import "../../widgets/cpuplus" as W
import "../../widgets/appcontrol" as Monitor
Window {
    id:root;width:860;height:700;visible:true;color:"#14101f"
    property int acquisitions:0
    property int releases:0
    property bool open:true
    property bool cpuContributorOpen:true
    property int selectedCalls:0
    property var target:null
    property alias sampleLoading:fixture.loading
    property real memorySome:1.5
    onMemorySomeChanged: if(fixture?.cpuDetailSample) {
        const current=fixture.cpuDetailSample;
        fixture.cpuDetailSample=Object.assign({},current,{pressurePercent:Object.assign({},current.pressurePercent,{memory:Object.assign({},current.pressurePercent.memory,{some:memorySome})})});
    }
    QtObject {
        id:fixture
        property var cpuDetailRequest:null
        property var cpuDetailSample:null
        property bool loading:false
        property double cpuDetailSampleAt:0
        function acquireCpuDetail(token,pid,birth) {
            if(cpuDetailRequest?.token===token&&cpuDetailRequest.pid===pid&&cpuDetailRequest.birth===birth)return true;
            root.acquisitions++;cpuDetailSampleAt=Date.now();
            cpuDetailRequest={token:token,pid:pid,birth:birth};
            cpuDetailSample={scope:"host",intervalMs:210,pressurePercent:{cpu:{some:12.5,full:0},memory:{some:root.memorySome,full:0.5},io:{some:3,full:null}},
                pid:pid,startTicks:birth,threadStatus:pid?"observed":"idle",threadCount:pid?2:0,sampledThreads:pid?2:0,bounded:false,
                threads:pid?[{tid:pid+1,startTicks:birth+1,comm:"QSGRenderThread",role:"RENDER NAME",cpuPercent:61.5,intervalMs:213,status:"observed"},
                    {tid:pid,startTicks:birth,comm:"quickshell",role:"MAIN",cpuPercent:32,intervalMs:213,status:"observed"}]:[]}
            return true;
        }
        function releaseCpuDetail(token) {
            if(cpuDetailRequest?.token!==token)return false;
            cpuDetailRequest=null;cpuDetailSample=null;cpuDetailSampleAt=0;root.releases++;return true;
        }
    }
    QtObject {
        id:cpuController
        property bool systemRebootArmed:false
        property string savedSystemWatchSourceId:""
        property string savedSystemWatchBoxId:""
        property var systemContributorTermGate:null
        property var record:({id:"system:cpu",category:"CPU",usage:30,metric:"CPU",role:"PROCESSOR",secondary:"TEST",detail:"SYNTHETIC",contributorsObserved:true})
        property var rows:[{name:"quickshell",comm:"quickshell",pid:42,startTicks:500,valueText:"61.5% CPU",killable:true},
            {name:"Unverified",comm:"",pid:44,startTicks:0,valueText:"4.0% CPU",killable:false}]
        function selectedResultIsSystemComponent(){return true;}
        function selectedResult(){return record;}
        function favoriteSourceItem(entry){return entry;}
        function systemAccent(entry){return "#ff931e";}
        function isMonitorBoxFavorite(entry,box){return false;}
        function toggleMonitorBoxFavorite(entry,box){}
        function systemRateMetricParts(entry){return [];}
        function systemIconFor(entry){return "C";}
        function systemComponentWarning(entry){return "TEST ONLY";}
        function runSystemComponentAction(entry,action){throw Error("unexpected action");}
        function contributorRows(entry){return rows;}
    }
    Monitor.SystemMonitorView {
        id:cpuMonitor;objectName:"actualCpuMonitor"
        x:0;width:Math.max(0,root.width-340);height:root.height;visible:root.cpuContributorOpen
        pinnedInstrument:true;controller:cpuController;psuTelemetry:null;psuActive:visible
        threadInspectionEnabled:true;inspectedThreadTarget:root.target
        onThreadInspectRequested:entry=>{root.selectedCalls++;root.target={pid:entry.pid,startTicks:entry.startTicks,comm:entry.comm};}
    }
    W.CpuPlusCpuActuatorPane {
        x:root.cpuContributorOpen?Math.max(0,root.width-340):0;width:root.cpuContributorOpen?Math.min(340,root.width):root.width;height:root.height
        visible:root.open;telemetry:fixture;target:root.target
        onClearTargetRequested:root.target=null
    }
}
