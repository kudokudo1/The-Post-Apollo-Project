import QtQuick
import QtQuick.Window
import "../../widgets/appcontrol" as W
Window {
    id:h
    visible:true;width:980;height:650;color:"#14101f"
    property bool appOpen:true
    property bool cpuOpen:false
    property int sequence:0
    property int count:144
    property alias source:fakeController
    function publish(reorder,changeIdentity) {
        const next=Array.from({length:count},(_,i)=>({
            name:"Synthetic "+i,comm:"Synthetic "+i,args:"fixture-"+i,
            pid:2000+i,startTicks:changeIdentity&&i===0?9999:420+i,
            valueText:(9000+sequence+i)+" KiB RSS",killable:true}));
        if(reorder)next.splice(0,0,next.pop());
        fakeController.rows=next;
        fakeController.record=Object.assign({},fakeController.record,
            {usage:60+sequence%20,contributorsObserved:true});
        sequence++;
    }
    QtObject {
        id: fakeController
        property string savedSystemWatchSourceId: ""
        property string savedSystemWatchBoxId: ""
        property bool systemRebootArmed: false
        property int calls: 0
        property var record: ({id:"memory:test", category:"MEMORY", usage:70, metric:"22 / 32 GiB",
            role:"ACTIVE RAM ALLOCATION", secondary:"22 GiB / 32 GiB", detail:"AVAILABLE 10 GiB",
            contributorNote:"Synthetic contributors", canDisconnect:false, canReconnect:false, canReboot:true})
        property var rows: Array.from({length:24}, (_,i)=>i===0
            ? {name:"ChatGPT",comm:"ChatGPT",args:"/usr/lib/chatgpt/ChatGPT --type=renderer --private-value=discarded",pid:1000,ppid:1001,startTicks:12,valueText:"12.5 MiB RSS",killable:false}
            : i===1 ? {name:"ChatGPT",comm:"ChatGPT",args:"/usr/lib/chatgpt/ChatGPT",pid:1001,ppid:999,startTicks:10,valueText:"12 MiB",killable:false}
            : {name:"synthetic " + i,pid:1000+i,valueText:"12 MiB",killable:false})
        property double testGraphClock: Date.now()
        readonly property var memoryProcessGraph: rows.map(row => Object.assign({cpuParsedAtMs:testGraphClock}, row))
        property var mockGotoWindows: []
        property int mockFocused: 0
        property bool mockHelper: false
        property bool mockHelperValid: true
        function memoryAppRootFor(entry, rows) {
            return mockHelper && mockHelperValid && entry.pid === 1000 ? rows[1] : null;
        }
        function memoryWindowsFor(entry) {
            return entry.pid === (mockHelper ? 1001 : 1000) ? mockGotoWindows : [];
        }
        function focusMemoryWindow(entry, id, rows, appOwner) {
            const owner = appOwner ? memoryAppRootFor(entry,rows) : entry;
            if (!owner || (appOwner && owner.pid !== appOwner.pid)
                || !memoryWindowsFor(owner).some(window => window.id === id)) return false;
            mockFocused=id;
            return true;
        }
        function selectedResultIsSystemComponent() { return true; }
        function selectedResult() { return record; }
        function favoriteSourceItem(entry) { return entry; }
        function systemAccent(entry) {
            return entry.category === "MEMORY" ? "#de45c8"
                : entry.category === "CPU" ? "#ff931e" : "#ffffff";
        }
        function isMonitorBoxFavorite(entry, box) { return false; }
        function toggleMonitorBoxFavorite(entry, box) { calls++; }
        function systemRateMetricParts(entry) { return []; }
        function systemIconFor(entry) { return "M"; }
        function systemComponentWarning(entry) { return "TEST ONLY"; }
        function runSystemComponentAction(entry, action) { calls++; }
        function contributorRows(entry) { return rows; }
        property var systemContributorTermGate: fakeGate
        function beginSystemContributorTermReview(entry) {
            if (fakeGate.pending || !rows.some(row=>row.killable&&row.pid===entry.pid&&row.startTicks===entry.startTicks&&row.comm===entry.comm))
                return {receipt: null, message: "STALE // NO ACTION"};
            fakeGate.pending = {pid:entry.pid, startTicks:entry.startTicks, name:entry.comm};
            fakeGate.feedback = "REVIEW ONLY";
            return {receipt: fakeGate.pending, message: fakeGate.feedback};
        }
        function confirmSystemContributorTerm(receipt) {
            if (fakeGate.pending !== receipt || !receipt) return false;
            calls++;
            fakeGate.pending = null;
            fakeGate.feedback = "FIXTURE DISPATCH";
            return true;
        }
        function cancelSystemContributorTerm(receipt) {
            if (fakeGate.pending !== receipt || !receipt) return false;
            fakeGate.pending = null;
            fakeGate.feedback = "CANCELLED";
            return true;
        }
    }
    QtObject {
        id: fakeGate
        property var pending: null
        property bool busy: false
        property string feedback: ""
    }

    Item {
        id:appHost;visible:h.appOpen;x:0;width:490;height:h.height
        Flickable {
            id:outer;objectName:"actualAppOuter";anchors.fill:parent;clip:true
            contentHeight:appView.implicitHeight
            W.SystemMonitorView {
                id:appView;objectName:"actualAppMonitor"
                width:outer.width
                controller:fakeController;psuTelemetry:null;psuActive:h.appOpen
                Component.onCompleted:{
                    if("legacyViewportHeight" in appView)
                        appView.legacyViewportHeight=Qt.binding(()=>outer.height)
                }
            }
        }
    }
    Item {
        visible:h.cpuOpen;x:500;width:470;height:h.height
        W.SystemMonitorView {
            id:cpuView;objectName:"actualCpuMonitor"
            anchors.fill:parent
            pinnedInstrument:true;controller:fakeController
            psuTelemetry:null;psuActive:h.cpuOpen
        }
    }
    function pending(){return fakeGate.pending}
    Component.onCompleted:publish(false,false)
}
