import QtQuick
import "../components"
import "../services/tomograph/KnowledgeAccountingView.js" as Accounting

Item {
    id: root
    property var reader: null
    property var latestReading: null
    signal captured(var snapshot)
    property string statusText: "No reading yet"
    readonly property var reading: latestReading ? latestReading.reading : null
    readonly property bool wideLayout: width >= 760
    function refresh() {
        const x=Accounting.normalize(typeof reader==="function"?reader():null);
        captured(x?{atMs:Date.now(),reading:x}:null);
        statusText=x?"Captured "+new Date().toLocaleTimeString():"No owner report available";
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
            GohuText { width: parent.width; text: root.statusText; color: Colors.white; font.pixelSize: 12; wrapMode: Text.Wrap }
            GohuText { width: parent.width; text: "Session counters from existing request boundaries. A reading does not launch a retrieval."; color: Colors.white; font.pixelSize: 12; wrapMode: Text.Wrap }
            Grid {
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
            GohuText { width: parent.width; text: "CPU time and RAM not measured. Forward wall-clock changes may distort durations."; color: Colors.white; font.pixelSize: 12; wrapMode: Text.Wrap }
        }
    }
}
