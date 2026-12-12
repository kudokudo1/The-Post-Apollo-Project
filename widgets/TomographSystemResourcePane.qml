import QtQuick
import "../components"

Item {
    id: root
    property var reader: null
    property var reading: null
    property string statusText: "No reading yet"
    readonly property bool wideLayout: width >= 760
    function refresh() {
        try {
            const x=typeof reader==="function"?reader():null;
            const keys=["attempts","successful","failed","expired","timed","totalMs","clockRejects","thermalRows","fanRows","systemRows"];
            if(!x || !keys.every(k=>Number.isSafeInteger(x[k])&&x[k]>=0)
                    || x.successful+x.failed+x.expired>x.attempts
                    || x.timed+x.clockRejects!==x.successful+x.failed+x.expired
                    || typeof x.loading!=="boolean" || typeof x.custodyPending!=="boolean"
                    || !["maxMs","lastMs"].every(k=>x[k]===null||(Number.isSafeInteger(x[k])&&x[k]>=0)))
                throw new Error("Invalid accounting");
            reading=x;
            statusText="Captured "+new Date().toLocaleTimeString();
        } catch(error) { reading=null; statusText="Reading unavailable"; }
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
            GohuText { width: parent.width; text: root.statusText; color: Colors.white; font.pixelSize: 12; wrapMode: Text.Wrap }
            GohuText {
                width: parent.width
                text: "Counts since the shared collector was created. Elapsed time includes worker execution, waiting, validation and publication before outcome accounting. It is not CPU time."
                color: Colors.white
                font.pixelSize: root.wideLayout?16:12
                wrapMode: Text.Wrap
            }
            Grid {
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
            GohuText { width: parent.width; text: !root.reading?"Worker state not read":root.reading.loading?"Acquisition in progress":root.reading.custodyPending?"Awaiting worker custody settlement":"No acquisition in custody"; color: Colors.white; font.pixelSize: 12; wrapMode: Text.Wrap }
            GohuText { width: parent.width; text: "Actual collector heap RAM and CPU time are not measured here. Forward wall-clock changes may distort durations."; color: Colors.white; font.pixelSize: 12; wrapMode: Text.Wrap }
        }
    }
}
