import QtQuick
import "../components"
import "../services/tomograph/SystemAccounting.js" as Accounting

Item {
    id: root
    property var reader: null
    property var latestReading: null
    property var savedReference: null
    property bool compareView: false
    readonly property var reading: latestReading ? latestReading.reading : null
    readonly property var interval: Accounting.compare(savedReference,latestReading)
    signal captured(var snapshot)
    signal baselineRequested()
    signal clearRequested()
    property string statusText: "No reading yet"
    readonly property bool wideLayout: width >= 760
    function refresh() {
        try {
            const x=Accounting.normalize(typeof reader==="function"?reader():null);
            if(!x) throw new Error("Invalid accounting");
            captured({atMs:Date.now(),reading:x});
            statusText="Captured "+new Date().toLocaleTimeString();
        } catch(error) { captured(null); statusText="Reading unavailable"; }
    }
    NeonScrollPaneV2 {
        anchors.fill: parent
        contentExtent: body.implicitHeight
        Column {
            id: body
            width: Math.max(0,parent.width-24)
            spacing: 10
            GohuText { width: parent.width; text: "SYSTEM TELEMETRY • COLLECTOR WORK"; color: Colors.orange; font.pixelSize: root.wideLayout?18:13; wrapMode: Text.Wrap }
            ActionButton {
                width: Math.min(parent.width,190)
                height: 32
                label: "READ ACCOUNTING"
                accentColor: Colors.orange
                onLeftClicked: root.refresh()
            }
            Row {
                width: Math.min(parent.width,420)
                spacing: 4
                ActionButton { width: (parent.width-4)/2; height: 32; label: "EXECUTION"; selected: !root.compareView; accentColor: Colors.orange; onLeftClicked: root.compareView=false }
                ActionButton { width: (parent.width-4)/2; height: 32; label: "COMPARE"; selected: root.compareView; accentColor: Colors.cyan; onLeftClicked: root.compareView=true }
            }
            GohuText { width: parent.width; text: root.statusText; color: Colors.white; font.pixelSize: 12; wrapMode: Text.Wrap }
            GohuText {
                width: parent.width
                text: "Counts since the shared collector was created. Elapsed time includes worker execution, waiting, validation and publication before outcome accounting. It is not CPU time."
                color: Colors.white
                font.pixelSize: root.wideLayout?16:12
                wrapMode: Text.Wrap
            }
            Grid {
                visible: !root.compareView
                id: cards
                width: parent.width
                columns: root.wideLayout?2:1
                spacing: 10
                Repeater {
                    model: [
                        {label:"ACQUISITION ATTEMPTS",key:"attempts",unit:"",why:"Requests reaching the existing worker launch boundary.",ink:Colors.orange},
                        {label:"SUCCESSFUL",key:"successful",unit:"",why:"Validated and published observations.",ink:Colors.orange},
                        {label:"FAILED",key:"failed",unit:"",why:"Rejected or failed acquisition outcomes.",ink:Colors.orange},
                        {label:"EXPIRED",key:"expired",unit:"",why:"Acquisitions that reached the existing deadline.",ink:Colors.orange},
                        {label:"LAST DURATION",key:"lastMs",unit:" ms",why:"Elapsed wall time to last measured outcome.",ink:Colors.orange},
                        {label:"MAX DURATION",key:"maxMs",unit:" ms",why:"Largest measured elapsed duration.",ink:Colors.orange},
                        {label:"TOTAL DURATION",key:"totalMs",unit:" ms",why:"Sum of measured outcome durations, excluding clock rejects.",ink:Colors.orange},
                        {label:"TIMED OUTCOMES",key:"timed",unit:"",why:"Outcomes with a valid elapsed duration.",ink:Colors.orange},
                        {label:"CLOCK REJECTS",key:"clockRejects",unit:"",why:"Outcomes with invalid elapsed time.",ink:Colors.orange},
                        {label:"THERMAL ROWS",key:"thermalRows",unit:"",why:"Current published temperature records, not bytes.",ink:Colors.magenta},
                        {label:"FAN ROWS",key:"fanRows",unit:"",why:"Current published fan records, not bytes.",ink:Colors.magenta},
                        {label:"SYSTEM ROWS",key:"systemRows",unit:"",why:"Current published system records, not bytes.",ink:Colors.magenta}
                    ]
                    delegate: SectionFrame {
                        id: card
                        required property var modelData
                        width: Math.max(0,(cards.width-cards.spacing*(cards.columns-1))/cards.columns)
                        height: metric.implicitHeight+16
                        inset: 8
                        borderColor: modelData.ink
                        fillColor: Colors.black
                        Column {
                            id: metric
                            width: parent.width
                            spacing: 6
                            GohuText { width: parent.width; text: card.modelData.label; color: card.modelData.ink; font.pixelSize: root.wideLayout?16:12; wrapMode: Text.Wrap }
                            GohuText {
                                width: parent.width
                                text: !root.reading||root.reading[card.modelData.key]===null||(card.modelData.key==="totalMs"&&!root.reading.timed)?"Not measured":String(root.reading[card.modelData.key])+card.modelData.unit
                                color: Colors.white
                                font.pixelSize: root.wideLayout?26:18
                                wrapMode: Text.Wrap
                            }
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
                GohuText { width: parent.width; color: Colors.white; font.pixelSize: 12; wrapMode: Text.Wrap; text: root.interval.status==="observed"?"Observation window: "+(root.interval.elapsedMs/1000).toFixed(3)+" s. Outcomes may straddle the window. Row counts are signed occupancy changes.":"Read accounting, set baseline, then capture a later reading." }
                TomographComparisonReadings {
                    width: parent.width
                    height: implicitHeight
                    comparisonRows: root.interval.rows
                    referenceTime: root.savedReference?new Date(root.savedReference.atMs).toLocaleTimeString():""
                    latestTime: root.latestReading?new Date(root.latestReading.atMs).toLocaleTimeString():""
                }
            }
            GohuText { width: parent.width; text: !root.reading?"Worker state not read":root.reading.loading?"Acquisition in progress":root.reading.custodyPending?"Awaiting worker custody settlement":"No acquisition in custody"; color: Colors.white; font.pixelSize: 12; wrapMode: Text.Wrap }
            GohuText { width: parent.width; text: "Actual collector heap RAM and CPU time are not measured here. Forward wall-clock changes may distort durations."; color: Colors.white; font.pixelSize: 12; wrapMode: Text.Wrap }
        }
    }
}
