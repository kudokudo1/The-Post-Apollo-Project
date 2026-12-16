import QtQuick
import "../components"
import "../services/tomograph/KnowledgeAccountingView.js" as Accounting

Item {
    id: root
    property var reader: null
    property var latestReading: null
    property var savedReference: null
    property bool compareView: false
    readonly property var interval: Accounting.compare(savedReference,latestReading)
    signal captured(var snapshot)
    signal baselineRequested()
    signal clearRequested()
    property string statusText: "No reading yet"
    readonly property var reading: latestReading ? latestReading.reading : null
    readonly property bool wideLayout: width >= 760
    function refresh() {
        try {
            const x=Accounting.normalize(typeof reader==="function"?reader():null);
            captured(x?{atMs:Date.now(),reading:x}:null);
            statusText=x?"Captured "+new Date().toLocaleTimeString():"No owner report available";
        } catch(e) { captured(null); statusText="Reading unavailable"; }
    }
    NeonScrollPaneV2 {
        anchors.fill: parent
        contentExtent: body.implicitHeight
        Column {
            id: body
            width: Math.max(0,parent.width-24)
            spacing: 10
            GohuText { width: parent.width; text: "KNOWLEDGE EXECUTION • REQUEST WORK"; color: Colors.orange; font.pixelSize: root.wideLayout?18:13; wrapMode: Text.Wrap }
            ActionButton { width: Math.min(parent.width,190); height: 32; label: "READ ACCOUNTING"; accentColor: Colors.orange; onLeftClicked: root.refresh() }
            Row {
                width: Math.min(parent.width,420)
                spacing: 4
                ActionButton { width: (parent.width-4)/2; height: 32; label: "EXECUTION"; selected: !root.compareView; accentColor: Colors.orange; onLeftClicked: root.compareView=false }
                ActionButton { width: (parent.width-4)/2; height: 32; label: "COMPARE"; selected: root.compareView; accentColor: Colors.cyan; onLeftClicked: root.compareView=true }
            }
            GohuText { width: parent.width; text: root.statusText; color: Colors.white; font.pixelSize: 12; wrapMode: Text.Wrap }
            GohuText { width: parent.width; text: "Session counters from existing request boundaries. A reading does not launch a retrieval."; color: Colors.white; font.pixelSize: 12; wrapMode: Text.Wrap }
            Grid {
                visible: !root.compareView
                id: cards
                width: parent.width
                columns: root.wideLayout?2:1
                spacing: 10
                Repeater {
                    model: [
                        {label:"ADMITTED",key:"admitted",unit:"",why:"Accepted local requests."},
                        {label:"SETTLED",key:"settled",unit:"",why:"Requests with terminal outcomes."},
                        {label:"READY",key:"ready",unit:"",why:"Validated retrievals."},
                        {label:"FAILED",key:"failed",unit:"",why:"Failed or invalid responses."},
                        {label:"CANCELLED",key:"cancelled",unit:"",why:"Cancelled requests."},
                        {label:"TIMED OUT",key:"timedOut",unit:"",why:"Requests exceeding deadline."},
                        {label:"LAUNCH ATTEMPTS",key:"launchAttempts",unit:"",why:"Existing worker launch boundary, not proof of process birth."},
                        {label:"ACCEPTED OUTPUT",key:"acceptedStdoutBytes",unit:" bytes",why:"UTF-8 output from successful requests, not heap memory."},
                        {label:"LAST DURATION",key:"lastMs",unit:" ms",why:"Elapsed wall time; not CPU time."},
                        {label:"MAX DURATION",key:"maxMs",unit:" ms",why:"Largest measured duration."},
                        {label:"TOTAL DURATION",key:"totalMs",unit:" ms",why:"Sum of valid elapsed durations."},
                        {label:"TIMED OUTCOMES",key:"timed",unit:"",why:"Valid elapsed samples."},
                        {label:"CLOCK REJECTS",key:"clockRejects",unit:"",why:"Invalid clock samples."}
                    ]
                    delegate: SectionFrame {
                        id: card
                        required property var modelData
                        width: Math.max(0,(cards.width-cards.spacing*(cards.columns-1))/cards.columns)
                        height: metric.implicitHeight+16
                        inset: 8
                        borderColor: Colors.orange
                        fillColor: Colors.black
                        Column {
                            id: metric
                            width: parent.width
                            spacing: 6
                            GohuText { width: parent.width; text: card.modelData.label; color: Colors.orange; font.pixelSize: root.wideLayout?16:12; wrapMode: Text.Wrap }
                            GohuText { width: parent.width; text: !root.reading||root.reading[card.modelData.key]===null||(card.modelData.key==="totalMs"&&!root.reading.timed)?"Not measured":String(root.reading[card.modelData.key])+card.modelData.unit; color: Colors.white; font.pixelSize: root.wideLayout?26:18; wrapMode: Text.Wrap }
                            GohuText { width: parent.width; text: card.modelData.why; color: Colors.white; font.pixelSize: root.wideLayout?14:11; wrapMode: Text.Wrap }
                        }
                    }
                }
            }
            Column {
                width: parent.width
                visible: root.compareView
                spacing: 8
                Row {
                    width: Math.min(parent.width,420)
                    spacing: 4
                    ActionButton { width: (parent.width-4)/2; height: 32; label: "SET BASELINE"; available: !!root.latestReading; onLeftClicked: root.baselineRequested() }
                    ActionButton { width: (parent.width-4)/2; height: 32; label: "CLEAR"; available: !!root.savedReference; onLeftClicked: root.clearRequested() }
                }
                GohuText { width: parent.width; color: Colors.white; font.pixelSize: 12; wrapMode: Text.Wrap; text: root.interval.status==="observed"?"Observation window: "+(root.interval.elapsedMs/1000).toFixed(3)+" s. Outcomes may straddle the window.": "Comparison // "+root.interval.status+" // Read accounting, set baseline, then read again." }
                TomographComparisonReadings {
                    width: parent.width
                    height: implicitHeight
                    comparisonRows: root.interval.rows
                    referenceTime: root.savedReference?new Date(root.savedReference.atMs).toLocaleTimeString():""
                    latestTime: root.latestReading?new Date(root.latestReading.atMs).toLocaleTimeString():""
                }
            }
            GohuText { width: parent.width; text: "CPU time and RAM not measured. Forward wall-clock changes may distort durations."; color: Colors.white; font.pixelSize: 12; wrapMode: Text.Wrap }
        }
    }
}
