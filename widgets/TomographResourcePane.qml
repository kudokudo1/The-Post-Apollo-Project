import QtQuick
import "../components"
import "../services/tomograph/ResourceAccounting.js" as Accounting

Item {
    id: root
    property var reader: null
    property var selfReader: null
    property var selfIntervalReport: null
    property string selfBaselineTime: ""
    property bool selfCanSetBaseline: false
    signal selfBaselineRequested()
    signal selfBaselineCleared()
    property var detailReader: null
    property bool detailView: false
    property var detailSnapshot: ({status:"not-read",usage:null})
    property string detailReadTime: ""
    property bool selfView: false
    property string selfInstrument: "memory"
    readonly property bool wideLayout: width >= 760
    property bool subjectLocked: false
    property var selfSnapshot: ({status:"not-read",usage:null})
    property string selfReadTime: ""
    readonly property var selfUsage: selfSnapshot.usage
    property var snapshot: ({status:"not-read",usage:null})
    property string readTime: ""
    readonly property var usage: snapshot.usage
    function refresh() {
        if(selfView) {
            try {
                selfSnapshot=typeof selfReader==="function" ? selfReader() : {status:"unavailable",usage:null};
            } catch(error) { selfSnapshot={status:"unavailable",usage:null}; }
            selfReadTime=new Date().toLocaleTimeString();
        } else if(detailView) {
            detailSnapshot=Accounting.readDetailHistory(detailReader);
            detailReadTime=new Date().toLocaleTimeString();
        } else {
            snapshot=Accounting.read(reader);
            readTime=new Date().toLocaleTimeString();
        }
    }
    Column {
        anchors.fill: parent
        spacing: 6
        Row {
            width: parent.width
            height: root.subjectLocked ? 0 : 26
            visible: !root.subjectLocked
            spacing: 4
            ActionButton {
                width: (parent.width-4)/2; height: 26
                label: "KILL STORE"
                selected: !root.selfView
                acceptedButtons: Qt.LeftButton
                onLeftClicked: root.selfView=false
            }
            ActionButton {
                width: (parent.width-4)/2; height: 26
                label: "SELF"
                selected: root.selfView
                accentColor: Colors.magenta
                acceptedButtons: Qt.LeftButton
                onLeftClicked: root.selfView=true
            }
        }
        Row {
            width: Math.min(parent.width,root.wideLayout?600:420)
            height: root.selfView ? 0 : 26
            visible: !root.selfView
            spacing: 4
            ActionButton {
                width: (parent.width-4)/2; height: 26
                label: "MINI HISTORY"
                selected: !root.detailView
                onLeftClicked: root.detailView=false
            }
            ActionButton {
                width: (parent.width-4)/2; height: 26
                label: "SELECTED DETAIL"
                selected: root.detailView
                onLeftClicked: root.detailView=true
            }
        }
        Row {
            width: Math.min(parent.width,root.wideLayout?600:420)
            height: root.selfView ? (root.wideLayout?38:28) : 0
            visible: root.selfView
            spacing: 4
            Repeater {
                model: [{id:"memory",label:"MEMORY",ink:Colors.magenta},{id:"execution",label:"EXECUTION",ink:Colors.orange},{id:"compare",label:"COMPARE",ink:Colors.cyan}]
                delegate: ActionButton {
                    required property var modelData
                    width: (parent.width-8)/3
                    height: parent.height
                    label: modelData.label
                    labelPixelSize: root.wideLayout?14:11
                    accentColor: modelData.ink
                    selected: root.selfInstrument===modelData.id
                    onLeftClicked: root.selfInstrument=modelData.id
                }
            }
        }
        GohuText {
            width: parent.width
            text: root.selfView ? "TOMOGRAPH • "+root.selfInstrument.toUpperCase() : root.detailView ? "KILL STORE // SELECTED DETAIL HISTORIES" : "KILL STORE // MINI HISTORY BANK"
            color: Colors.orange
            font.pixelSize: root.wideLayout ? 16 : 12
        }
        Row {
            width: parent.width
            height: 26
            spacing: 5
            ActionButton {
                width: root.wideLayout?190:136; height: 26
                labelPixelSize: root.wideLayout?14:11
                label: "READ ACCOUNTING"
                accentColor: Colors.orange
                acceptedButtons: Qt.LeftButton
                onLeftClicked: root.refresh()
            }
            GohuText {
                width: Math.max(0,parent.width-(root.wideLayout?195:141))
                height: 26
                text: root.selfView ? root.selfSnapshot.status.toUpperCase() + (root.selfReadTime ? " // "+root.selfReadTime : "") : root.detailView ? root.detailSnapshot.status.toUpperCase() + (root.detailReadTime ? " // "+root.detailReadTime : "") : root.snapshot.status.toUpperCase() + (root.readTime ? " // "+root.readTime : "")
                color: Colors.white
                font.pixelSize: root.wideLayout ? 13 : 10
                wrapMode: Text.Wrap
                verticalAlignment: Text.AlignVCenter
            }
        }
        NeonScrollPaneV2 {
            visible: !root.selfView && !root.detailView
            width: parent.width
            height: visible ? Math.max(0,parent.height-y) : 0
            contentExtent: contents.implicitHeight
            Column {
                id: contents
                width: Math.max(0,parent.width-24)
                spacing: 10
                Row {
                    width: parent.width
                    height: 106
                    spacing: 8
                    // A real bounded ratio only. Unbounded counts stay numeric.
                    AutomotiveDial {
                        width: Math.min(106,parent.width*0.40)
                        height: width
                        faceDiameter: Math.max(0,width-20)
                        powered: !!root.usage && root.usage.allocatedSlots>0
                        fraction: powered ? root.usage.occupiedSlots/root.usage.allocatedSlots : 0
                        accentColor: Colors.cyan
                        structuralColor: Colors.magenta
                        armStyle: "industrial"
                        scaleStyle: "none"
                        showValue: false
                        showSetValue: false
                        showGlow: false
                    }
                    Column {
                        width: Math.max(0,parent.width-Math.min(106,parent.width*0.40)-8)
                        spacing: 4
                        GohuText {
                            width: parent.width
                            text: "SLOT OCCUPANCY"
                            color: Colors.cyan
                            font.pixelSize: root.wideLayout ? 16 : 12
                        }
                        GohuText {
                            width: parent.width
                            text: root.usage ? root.usage.occupiedSlots+" / "+root.usage.allocatedSlots : "-- / --"
                            color: Colors.cyan
                            font.pixelSize: 16
                            wrapMode: Text.Wrap
                        }
                        GohuText {
                            width: parent.width
                            text: root.usage && root.usage.allocatedSlots>0 ? (100*root.usage.occupiedSlots/root.usage.allocatedSlots).toFixed(1)+"% OF LOGICAL SLOTS" : "RATIO UNAVAILABLE"
                            color: Colors.white
                            font.pixelSize: root.wideLayout ? 13 : 10
                            wrapMode: Text.Wrap
                        }
                    }
                }
                GohuText {
                    width: parent.width
                    text: "RETAINED DATA • NOT RAM USAGE"
                    color: Colors.magenta
                    font.pixelSize: root.wideLayout ? 18 : 13
                    wrapMode: Text.Wrap
                }
                Repeater {
                    model: [["PROCESS RECORDS","processRecords","Retained process-history records."],["DISCONTINUOUS RECORDS","discontinuousRecords","Records marked with a break in measurement continuity. Zero means none are marked."],["FAVORITE RECORDS","favoriteRecords","Retained history records associated with favorites."],["NUMERIC BUFFERS","numericBuffers","Containers holding numeric history samples."],["OBSERVATION BUFFERS","observationBuffers","Containers holding observation history."],["RETAINED OBJECTS","retainedObservationObjects","Observation objects still retained in history."]]
                    delegate: SectionFrame {
                        required property var modelData
                        width: contents.width
                        height: metricBody.implicitHeight+16
                        inset: 8
                        borderColor: Colors.magenta
                        fillColor: Colors.black
                        Column {
                            id: metricBody
                            width: parent.width
                            spacing: 6
                            GohuText { width: parent.width; text: modelData[0]; color: Colors.magenta; font.pixelSize: root.wideLayout ? 16 : 12; wrapMode: Text.Wrap }
                            GohuText { width: parent.width; text: root.usage ? String(root.usage[modelData[1]]) : "Not read"; color: Colors.white; font.pixelSize: root.wideLayout ? 26 : 18; wrapMode: Text.Wrap }
                            GohuText { width: parent.width; text: modelData[2]; color: Colors.white; font.pixelSize: root.wideLayout ? 14 : 11; wrapMode: Text.Wrap }
                        }
                    }
                }
                GohuText {
                    width: parent.width
                    text: "Actual allocated RAM: not measured"
                    color: Colors.white
                    font.pixelSize: root.wideLayout ? 16 : 12
                }
                GohuText {
                    width: parent.width
                    text: "MANUAL SNAPSHOT // STRUCTURAL COUNTS, NOT RAM OR CPU USAGE"
                    color: Colors.white
                    font.pixelSize: root.wideLayout ? 13 : 10
                    wrapMode: Text.Wrap
                }
            }
        }
        Loader {
            width: parent.width
            height: active ? Math.max(0,parent.height-y) : 0
            active: !root.selfView && root.detailView
            visible: active
            sourceComponent: TomographDetailHistoryPane { snapshot: root.detailSnapshot }
        }
        NeonScrollPaneV2 {
            visible: root.selfView && root.selfInstrument==="memory"
            width: parent.width
            height: visible ? Math.max(0,parent.height-y) : 0
            contentExtent: selfContents.implicitHeight
            Column {
                id: selfContents
                width: Math.max(0,parent.width-24)
                spacing: 5
                Row {
                    width: parent.width
                    height: 106
                    spacing: 8
                    AutomotiveDial {
                        width: Math.min(106,parent.width*0.40)
                        height: width
                        faceDiameter: Math.max(0,width-20)
                        powered: !!root.selfUsage && root.selfUsage.allocatedSlots>0
                        fraction: powered ? root.selfUsage.occupiedSlots/root.selfUsage.allocatedSlots : 0
                        accentColor: Colors.magenta
                        structuralColor: Colors.cyan
                        armStyle: "industrial"
                        scaleStyle: "none"
                        showValue: false
                        showSetValue: false
                        showGlow: false
                    }
                    Column {
                        width: Math.max(0,parent.width-Math.min(106,parent.width*0.40)-8)
                        spacing: 4
                        GohuText {
                            width: parent.width
                            text: "ACTIVITY BANK OCCUPANCY"
                            color: Colors.magenta
                            font.pixelSize: root.wideLayout ? 14 : 11
                            wrapMode: Text.Wrap
                        }
                        GohuText {
                            width: parent.width
                            text: root.selfUsage ? root.selfUsage.occupiedSlots+" / "+root.selfUsage.allocatedSlots : "-- / --"
                            color: Colors.magenta
                            font.pixelSize: 16
                        }
                    }
                }
                GohuText {
                    width: parent.width
                    text: "RETAINED DATA • NOT RAM USAGE"
                    color: Colors.magenta
                    font.pixelSize: root.wideLayout ? 18 : 13
                    wrapMode: Text.Wrap
                }
                Repeater {
                    model: [["TOTAL RECORDED","totalRecorded","Reports retained or previously overwritten since this bank was created."],["OVERWRITTEN EVENTS","overwrittenEvents","Old reports replaced when the bounded activity bank fills."],["OBSERVED CHANNELS","observedChannels","Distinct channels that have reported a value."]]
                    delegate: SectionFrame {
                        required property var modelData
                        width: selfContents.width
                        height: metricBody.implicitHeight+16
                        inset: 8
                        borderColor: Colors.magenta
                        fillColor: Colors.black
                        Column {
                            id: metricBody
                            width: parent.width
                            spacing: 6
                            GohuText { width: parent.width; text: modelData[0]; color: Colors.magenta; font.pixelSize: root.wideLayout ? 16 : 12; wrapMode: Text.Wrap }
                            GohuText { width: parent.width; text: root.selfUsage ? String(root.selfUsage[modelData[1]]) : "Not read"; color: Colors.white; font.pixelSize: root.wideLayout ? 26 : 18; wrapMode: Text.Wrap }
                            GohuText { width: parent.width; text: modelData[2]; color: Colors.white; font.pixelSize: root.wideLayout ? 14 : 11; wrapMode: Text.Wrap }
                        }
                    }
                }
                GohuText {
                    width: parent.width
                    text: "Actual allocated RAM: not measured"
                    color: Colors.white
                    font.pixelSize: root.wideLayout ? 16 : 12
                }
                GohuText {
                    width: parent.width
                    text: "SESSION-LOCAL BANK ONLY // NOT TOTAL WIDGET MEMORY"
                    color: Colors.white
                    font.pixelSize: root.wideLayout ? 13 : 10
                    wrapMode: Text.Wrap
                }
            }
        }
        NeonScrollPaneV2 {
            visible: root.selfView && root.selfInstrument==="execution"
            width: parent.width
            height: visible ? Math.max(0,parent.height-y) : 0
            contentExtent: executionContents.implicitHeight
            Column {
                id: executionContents
                width: Math.max(0,parent.width-24)
                spacing: 12
                GohuText {
                    width: parent.width
                    text: "How much work has Tomograph itself performed? These elapsed durations are not CPU usage."
                    color: Colors.white
                    font.pixelSize: root.wideLayout ? 16 : 12
                    wrapMode: Text.Wrap
                }
                GohuText {
                    width: parent.width
                    text: "EXECUTION • SINCE TOMOGRAPH STARTED"
                    color: Colors.orange
                    font.pixelSize: root.wideLayout ? 14 : 11
                    wrapMode: Text.Wrap
                }
                Repeater {
                    model: ["reports","accepted","ignored","reads"]
                    delegate: GohuText {
                        required property string modelData
                        width: executionContents.width
                        readonly property var evidence: root.selfUsage ? root.selfUsage.observation : null
                        text: (modelData==="reads"?"PREVIOUS SELF READS":modelData.toUpperCase())+" // "+(evidence?evidence[modelData]:"--")
                        color: Colors.orange
                        font.pixelSize: root.wideLayout ? 14 : 11
                        wrapMode: Text.Wrap
                    }
                }
                Repeater {
                    model: ["reportTiming","readTiming","projectionTiming","frameTiming","paintTiming"]
                    delegate: Column {
                        id: timingRow
                        required property string modelData
                        readonly property var evidence: root.selfUsage ? root.selfUsage.observation : null
                        readonly property var timing: evidence ? evidence[modelData] : null
                        width: executionContents.width
                        spacing: 2
                        GohuText {
                            width: parent.width
                            text: ({"reportTiming":"REPORT HANDLER","readTiming":"SELF REPORT BUILD","projectionTiming":"TIMELINE PROJECTION","frameTiming":"GRAPH FRAME BUILD","paintTiming":"EXPLICIT TRACE PAINT"})[timingRow.modelData]+" // LAST "+(!timingRow.timing||timingRow.timing.lastMs===null?"--":timingRow.timing.lastMs)+" / AVG "+(timingRow.timing&&timingRow.timing.count?(timingRow.timing.totalMs/timingRow.timing.count).toFixed(1):"--")+" / MAX "+(!timingRow.timing||timingRow.timing.maxMs===null?"--":timingRow.timing.maxMs)+" ms"
                            color: Colors.white
                            font.pixelSize: root.wideLayout ? 14 : 11
                            wrapMode: Text.Wrap
                        }
                        GohuText {
                            width: parent.width
                            text: "TOTAL "+(!timingRow.timing||!timingRow.timing.count?"--":timingRow.timing.totalMs)+" ms / TIMED "+(timingRow.timing?timingRow.timing.count:"--")+" / CLOCK REJECTS "+(timingRow.timing?timingRow.timing.clockRejects:"--")
                            color: Colors.white
                            font.pixelSize: root.wideLayout ? 13 : 10
                            wrapMode: Text.Wrap
                        }
                    }
                }
                GohuText {
                    width: parent.width
                    text: "WALL-CLOCK ESTIMATES // PREVIOUS COMPLETED SELF READS ONLY; TRACE PAINT IS JS DRAW COMMAND TIME, NOT GPU OR COMPOSITOR TIME; OTHER PANELS EXCLUDED"
                    color: Colors.white
                    font.pixelSize: root.wideLayout ? 13 : 10
                    wrapMode: Text.Wrap
                }
            }
        }
        NeonScrollPaneV2 {
            visible: root.selfView && root.selfInstrument==="compare"
            width: parent.width
            height: visible ? Math.max(0,parent.height-y) : 0
            contentExtent: compareContents.implicitHeight
            Column {
                id: compareContents
                width: Math.max(0,parent.width-24)
                spacing: 12
                GohuText {
                    width: parent.width
                    text: "Read accounting, save that reading as a reference, then read again after the activity you want to measure."
                    color: Colors.white
                    font.pixelSize: root.wideLayout ? 16 : 12
                    wrapMode: Text.Wrap
                }
                GohuText {
                    width: parent.width
                    text: "COMPARE TWO READINGS"
                    color: Colors.magenta
                    font.pixelSize: root.wideLayout ? 16 : 12
                }
                Row {
                    width: parent.width
                    height: 26
                    spacing: 4
                    ActionButton {
                        width: (parent.width-4)/2; height: 26
                        label: "SET BASELINE"
                        available: root.selfCanSetBaseline
                        acceptedButtons: Qt.LeftButton
                        onLeftClicked: root.selfBaselineRequested()
                    }
                    ActionButton {
                        width: (parent.width-4)/2; height: 26
                        label: "CLEAR"
                        available: root.selfBaselineTime!==""
                        acceptedButtons: Qt.LeftButton
                        onLeftClicked: root.selfBaselineCleared()
                    }
                }
                GohuText {
                    width: parent.width
                    text: "Saved reference: "+(root.selfBaselineTime||"none")
                    color: Colors.cyan
                    font.pixelSize: root.wideLayout ? 14 : 11
                    wrapMode: Text.Wrap
                }
                GohuText {
                    width: parent.width
                    readonly property var result: root.selfIntervalReport
                    text: !result||result.status==="no-pair" ? "READ ACCOUNTING / SET BASELINE / READ AGAIN" :
                        result.status==="invalid-clock" ? "NEED A LATER VALID READING" :
                        result.status!=="observed" ? result.status.toUpperCase() :
                        "WINDOW "+(result.elapsedMs/1000).toFixed(3)+" s // REPORTS "+result.counts.reports+" / ACCEPTED "+result.counts.accepted+" / IGNORED "+result.counts.ignored+" / SELF READS "+result.counts.reads
                    color: Colors.white
                    font.pixelSize: root.wideLayout ? 14 : 11
                    wrapMode: Text.Wrap
                }
                Repeater {
                    model: root.selfIntervalReport && root.selfIntervalReport.status==="observed" ? root.selfIntervalReport.rows : []
                    delegate: Column {
                        id: intervalRow
                        required property var modelData
                        width: compareContents.width
                        spacing: 2
                        GohuText {
                            width: parent.width
                            text: ({"reportTiming":"REPORT HANDLER","readTiming":"SELF REPORT BUILD","projectionTiming":"TIMELINE PROJECTION","frameTiming":"GRAPH FRAME BUILD","paintTiming":"EXPLICIT TRACE PAINT"})[intervalRow.modelData.id]
                            color: Colors.magenta
                            font.pixelSize: root.wideLayout ? 14 : 11
                            wrapMode: Text.Wrap
                        }
                        GohuText {
                            width: parent.width
                            text: "TOTAL "+(intervalRow.modelData.totalMs===null?"--":intervalRow.modelData.totalMs)+" ms / TIMED "+(intervalRow.modelData.count===null?"--":intervalRow.modelData.count)+" / CLOCK REJECTS "+(intervalRow.modelData.clockRejects===null?"--":intervalRow.modelData.clockRejects)+" / CALLS/s "+(intervalRow.modelData.rate===null?"--":intervalRow.modelData.rate.toFixed(2))
                            color: Colors.white
                            font.pixelSize: root.wideLayout ? 14 : 11
                            wrapMode: Text.Wrap
                        }
                    }
                }
                GohuText {
                    width: parent.width
                    text: "MANUAL WINDOW // BASELINE SURVIVES VIEW CHANGES; INCLUDES TRANSITIONS AND PRIOR COMPLETED READS. TIMINGS MAY OVERLAP, NOT CPU TIME."
                    color: Colors.white
                    font.pixelSize: root.wideLayout ? 13 : 10
                    wrapMode: Text.Wrap
                }
            }
        }
    }
}
