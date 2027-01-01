import QtQuick
import "../components"
import "../services/tomograph/ResourceAccounting.js" as Accounting

Item {
    id: root
    property var reader: null
    readonly property bool wideLayout: width >= 760
    property var snapshot: ({status:"not-read",usage:null})
    property string readTime: ""
    property string viewMode: "overview"
    readonly property bool overviewMode: viewMode==="overview"
    property var accountingBaseline: null
    property var accountingCurrent: null
    readonly property var intervalReport: viewMode==="interval" ? Accounting.executionInterval(accountingBaseline,accountingCurrent) : null
    property string overviewOrder: "handler"
    readonly property var overviewRows: overviewMode ? Accounting.executionOverview(snapshot,overviewOrder) : []
    function refresh() {
        snapshot=Accounting.readTelemetry(reader)
        const atMs=Date.now()
        accountingCurrent={snapshot:snapshot,atMs:atMs}
        readTime=new Date(atMs).toLocaleTimeString()
    }
    Column {
        id: header
        width: parent.width
        spacing: 6
        GohuText {
            width: parent.width
            text: "PROCESS TELEMETRY • MEASUREMENTS"
            color: Colors.orange
            font.pixelSize: root.wideLayout ? 16 : 12
            wrapMode: Text.Wrap
        }
        Row {
            width: parent.width
            height: root.wideLayout ? 36 : 26
            spacing: 5
            ActionButton {
                width: root.wideLayout ? 190 : 136; height: parent.height
                labelPixelSize: root.wideLayout ? 15 : 11
                label: "READ ACCOUNTING"
                accentColor: Colors.orange
                acceptedButtons: Qt.LeftButton
                onLeftClicked: root.refresh()
            }
            GohuText {
                width: Math.max(0,parent.width-(root.wideLayout?195:141))
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                text: root.snapshot.status==="not-read" ? "No reading yet" : root.snapshot.status==="observed" ? "Captured "+root.readTime : "Reading unavailable"
                color: Colors.white
                font.pixelSize: root.wideLayout ? 13 : 10
                wrapMode: Text.Wrap
            }
        }
        Row {
            width: Math.min(parent.width,root.wideLayout ? 720 : 520)
            height: root.wideLayout ? 38 : 26
            spacing: 4
            ActionButton {
                width: (parent.width-12)/4; height: parent.height
                labelPixelSize: root.wideLayout ? 14 : 11
                label: "EXECUTION"; selected: root.overviewMode
                acceptedButtons: Qt.LeftButton
                onLeftClicked: root.viewMode="overview"
            }
            ActionButton {
                width: (parent.width-12)/4; height: parent.height
                labelPixelSize: root.wideLayout ? 14 : 11
                label: "MEMORY"; selected: root.viewMode==="memory"
                accentColor: Colors.magenta
                acceptedButtons: Qt.LeftButton
                onLeftClicked: root.viewMode="memory"
            }
            ActionButton {
                width: (parent.width-12)/4; height: parent.height
                labelPixelSize: root.wideLayout ? 14 : 11
                label: "EVIDENCE"; selected: root.viewMode==="detail"
                acceptedButtons: Qt.LeftButton
                onLeftClicked: root.viewMode="detail"
            }
            ActionButton {
                width: (parent.width-12)/4; height: parent.height
                labelPixelSize: root.wideLayout ? 14 : 11
                label: "COMPARE"; selected: root.viewMode==="interval"
                acceptedButtons: Qt.LeftButton
                onLeftClicked: root.viewMode="interval"
            }
        }
    }
    Loader {
        anchors.top: header.bottom
        anchors.topMargin: 5
        anchors.bottom: parent.bottom
        width: parent.width
        active: root.overviewMode
        visible: active
        sourceComponent: TomographExecutionOverview {
            rows: root.overviewRows
            order: root.overviewOrder
            onOrderRequested: function(value) { root.overviewOrder=value }
        }
    }
    Loader {
        anchors.top: header.bottom
        anchors.topMargin: 5
        anchors.bottom: parent.bottom
        width: parent.width
        active: root.viewMode==="interval"
        visible: active
        sourceComponent: TomographExecutionInterval {
            report: root.intervalReport
            comparisonRows: Accounting.comparisonReadings(root.accountingBaseline,root.accountingCurrent)
            latestTime: root.accountingCurrent ? new Date(root.accountingCurrent.atMs).toLocaleTimeString() : ""
            baselineTime: root.accountingBaseline ? new Date(root.accountingBaseline.atMs).toLocaleTimeString() : ""
            canSetBaseline: !!root.accountingCurrent && root.accountingCurrent.snapshot.status==="observed"
            onBaselineRequested: root.accountingBaseline=root.accountingCurrent
            onClearRequested: root.accountingBaseline=null
        }
    }
    Loader {
        anchors.top: header.bottom
        anchors.topMargin: 5
        anchors.bottom: parent.bottom
        width: parent.width
        active: root.viewMode==="memory"
        visible: active
        sourceComponent: TomographTelemetryMemoryPane { snapshot: root.snapshot }
    }
    NeonScrollPaneV2 {
        anchors.top: header.bottom
        anchors.topMargin: 5
        anchors.bottom: parent.bottom
        width: parent.width
        visible: root.viewMode==="detail"
        contentExtent: body.implicitHeight
        Column {
            id: body
            width: Math.max(0,parent.width-24)
            spacing: 12
            GohuText {
                width: parent.width
                text: "Detailed collector evidence. These counters and lifecycle flags describe how measurements are obtained; they are not system utilization."
                color: Colors.white
                font.pixelSize: root.wideLayout ? 16 : 12
                wrapMode: Text.Wrap
            }
            Repeater {
                model: [{id:"primary",label:"PRIMARY SAMPLER"},{id:"cpuDetail",label:"APOLLO CONSOLE DETAIL SAMPLER"}]
                delegate: Column {
                    id: owner
                    required property var modelData
                    readonly property var usage: root.snapshot.usage ? root.snapshot.usage[modelData.id] : null
                    width: body.width
                    spacing: 7
                    GohuText {
                        width: parent.width
                        text: owner.modelData.label
                        color: Colors.magenta
                        font.pixelSize: root.wideLayout ? 16 : 12
                    }
                    Repeater {
                        model: [
                            ["PROCESS ROWS","rowCount"],
                            ["SNAPSHOT CPU ENTRIES","snapshotCpuEntries"],
                            ["SNAPSHOT I/O ENTRIES","snapshotIoEntries"],
                            ["MINI CPU ENTRIES","miniCpuEntries"],
                            ["MINI I/O ENTRIES","miniIoEntries"],
                            ["DETAIL REQUEST FIELDS","detailRequestFields"],
                            ["DETAIL BASELINE","detailBaselinePresent"]
                        ]
                        delegate: Row {
                            required property var modelData
                            width: owner.width
                            GohuText {
                                width: parent.width*0.68
                                text: modelData[0]
                                color: Colors.cyan
                                font.pixelSize: root.wideLayout ? 14 : 11
                                wrapMode: Text.Wrap
                            }
                            GohuText {
                                width: parent.width*0.32
                                text: !owner.usage || owner.usage[modelData[1]]===null ? "--" : typeof owner.usage[modelData[1]]==="boolean" ? (owner.usage[modelData[1]]?"PRESENT":"ABSENT") : String(owner.usage[modelData[1]])
                                color: Colors.white
                                font.pixelSize: root.wideLayout ? 14 : 11
                                horizontalAlignment: Text.AlignRight
                            }
                        }
                    }
                    GohuText {
                        width: parent.width
                        text: "EXECUTION EVIDENCE // OWNER-LIFETIME COUNTERS"
                        color: Colors.magenta
                        font.pixelSize: root.wideLayout ? 14 : 11
                        wrapMode: Text.Wrap
                    }
                    GohuText {
                        width: parent.width
                        readonly property var evidence: owner.usage ? owner.usage.executionEvidence : null
                        text: "CENSUS / MINI TICKETS ISSUED // "+(evidence ? evidence.historyTicketsIssued : "--")
                        color: Colors.cyan
                        font.pixelSize: root.wideLayout ? 14 : 11
                        wrapMode: Text.Wrap
                    }
                    GohuText {
                        width: parent.width
                        readonly property var evidence: owner.usage ? owner.usage.executionEvidence : null
                        text: "COMPLETION DIAGNOSTIC // "+(!evidence ? "UNKNOWN" : evidence.completionProbeEnabled ? "ENABLED" : "DISABLED")
                        color: Colors.white
                        font.pixelSize: root.wideLayout ? 14 : 11
                        wrapMode: Text.Wrap
                    }
                    GohuText {
                        width: parent.width
                        readonly property var evidence: owner.usage ? owner.usage.executionEvidence : null
                        text: "INSTRUMENTED CALLBACKS // "+(evidence && evidence.completionCallbacksObserved!==null ? evidence.completionCallbacksObserved : "--")
                        color: Colors.cyan
                        font.pixelSize: root.wideLayout ? 14 : 11
                        wrapMode: Text.Wrap
                    }
                    Repeater {
                        model: ["snapshot","mini","detail"]
                        delegate: Column {
                            id: acquisition
                            required property string modelData
                            readonly property var stream: owner.usage ? owner.usage[modelData] : null
                            readonly property var lifecycle: stream ? stream.lifecycle : null
                            readonly property var counts: owner.usage && owner.usage.acquisitionCounts ? owner.usage.acquisitionCounts[modelData] : null
                            readonly property var timing: counts ? counts.timing : null
                            readonly property var completion: counts ? counts.completionTiming : null
                            width: owner.width
                            spacing: 7
                            GohuText {
                                width: parent.width
                                text: acquisition.modelData.toUpperCase()+" // "+(!acquisition.stream ? "--" : !acquisition.stream.present ? "NO SETTLEMENT" : "OUT "+(acquisition.stream.stdoutUnits===null?"--":acquisition.stream.stdoutUnits)+" / ERR "+(acquisition.stream.stderrUnits===null?"--":acquisition.stream.stderrUnits))
                                color: Colors.orange
                                font.pixelSize: root.wideLayout ? 14 : 11
                                wrapMode: Text.Wrap
                            }
                            GohuText {
                                width: parent.width
                                text: !acquisition.counts ? "ACQUISITION COUNTS // UNKNOWN" :
                                    "EXEC ATTEMPTS "+acquisition.counts.attempts+" / SETTLED "+acquisition.counts.settled
                                color: Colors.cyan
                                font.pixelSize: root.wideLayout ? 14 : 11
                                wrapMode: Text.Wrap
                            }
                            GohuText {
                                width: parent.width
                                text: !acquisition.counts ? "TRANSPORT OUTCOMES // UNKNOWN" :
                                    "OK "+acquisition.counts.successful+" / FAILED "+acquisition.counts.failed+" / EXPIRED "+acquisition.counts.expired
                                color: Colors.white
                                font.pixelSize: root.wideLayout ? 14 : 11
                                wrapMode: Text.Wrap
                            }
                            GohuText {
                                width: parent.width
                                text: !acquisition.timing || acquisition.timing.intervalMs===null ? "LAST ATTEMPT INTERVAL // UNKNOWN" :
                                    "LAST INTERVAL "+acquisition.timing.intervalMs+" ms / "+(1000/acquisition.timing.intervalMs).toFixed(2)+" ATTEMPTS/s (INTERVAL)"
                                color: Colors.cyan
                                font.pixelSize: root.wideLayout ? 14 : 11
                                wrapMode: Text.Wrap
                            }
                            GohuText {
                                width: parent.width
                                text: !acquisition.timing ? "SETTLEMENT TIMING // UNKNOWN" :
                                    "LAST "+(acquisition.timing.durationMs===null?"--":acquisition.timing.durationMs)+" / AVG "+(acquisition.timing.durationCount?(acquisition.timing.durationTotalMs/acquisition.timing.durationCount).toFixed(1):"--")+" / MAX "+(acquisition.timing.durationMaxMs===null?"--":acquisition.timing.durationMaxMs)+" ms"
                                color: Colors.white
                                font.pixelSize: root.wideLayout ? 14 : 11
                                wrapMode: Text.Wrap
                            }
                            GohuText {
                                width: parent.width
                                text: !acquisition.timing ? "TIMING SAMPLES // UNKNOWN" :
                                    "TIMED "+acquisition.timing.durationCount+" / CLOCK REJECTIONS "+acquisition.timing.clockRejects
                                color: Colors.white
                                font.pixelSize: root.wideLayout ? 13 : 10
                                wrapMode: Text.Wrap
                            }
                            GohuText {
                                width: parent.width
                                text: !acquisition.completion ? "POST-SETTLEMENT HANDLER // UNKNOWN" :
                                    "HANDLER LAST "+(acquisition.completion.lastMs===null?"--":acquisition.completion.lastMs)+" / AVG "+(acquisition.completion.count?(acquisition.completion.totalMs/acquisition.completion.count).toFixed(1):"--")+" / MAX "+(acquisition.completion.maxMs===null?"--":acquisition.completion.maxMs)+" ms"
                                color: Colors.magenta
                                font.pixelSize: root.wideLayout ? 14 : 11
                                wrapMode: Text.Wrap
                            }
                            GohuText {
                                width: parent.width
                                text: !acquisition.completion ? "HANDLER SAMPLES // UNKNOWN" :
                                    "HANDLER TIMED "+acquisition.completion.count+" / CLOCK REJECTIONS "+acquisition.completion.clockRejects
                                color: Colors.white
                                font.pixelSize: root.wideLayout ? 13 : 10
                                wrapMode: Text.Wrap
                            }
                            GohuText {
                                width: parent.width
                                text: !acquisition.lifecycle ? "LIFECYCLE // UNKNOWN" :
                                    "PROCESS "+(acquisition.lifecycle.running?"RUNNING":"NOT RUNNING")+" / LOADING "+(acquisition.lifecycle.loading?"YES":"NO")
                                color: Colors.cyan
                                font.pixelSize: root.wideLayout ? 14 : 11
                                wrapMode: Text.Wrap
                            }
                            GohuText {
                                width: parent.width
                                text: !acquisition.lifecycle || !acquisition.stream.present ? "SETTLEMENT FLAGS // UNKNOWN" :
                                    "OUT "+(acquisition.lifecycle.stdoutDone?"DONE":"PENDING")+" / ERR "+(acquisition.lifecycle.stderrDone?"DONE":"PENDING")+" / EXIT "+(acquisition.lifecycle.exited?"SEEN":"PENDING")+" / EXPIRED "+(acquisition.lifecycle.expired?"YES":"NO")
                                color: acquisition.lifecycle && acquisition.lifecycle.expired ? Colors.orange : Colors.white
                                font.pixelSize: root.wideLayout ? 13 : 10
                                wrapMode: Text.Wrap
                            }
                        }
                    }
                    Rectangle { width: parent.width; height: 1; color: Colors.cyan; opacity: 0.5 }
                }
            }
            GohuText {
                width: parent.width
                text: "COUNTS SINCE OWNER CREATION // TRANSPORT OK DOES NOT GUARANTEE VALID OR PUBLISHED DATA"
                color: Colors.white
                font.pixelSize: root.wideLayout ? 13 : 10
                wrapMode: Text.Wrap
            }
            GohuText {
                width: parent.width
                text: "WALL-CLOCK ESTIMATES // SETTLEMENT INCLUDES STREAM DRAIN; HANDLER INCLUDES SYNCHRONOUS RESULT HANDLING, NOT CPU TIME"
                color: Colors.white
                font.pixelSize: root.wideLayout ? 13 : 10
                wrapMode: Text.Wrap
            }
            GohuText {
                width: parent.width
                text: "STREAM COUNTS // STRING CODE UNITS, NOT BYTES"
                color: Colors.white
                font.pixelSize: root.wideLayout ? 13 : 10
                wrapMode: Text.Wrap
            }
            GohuText {
                width: parent.width
                text: "HEAP / COLLECTOR BUFFER BYTES // UNKNOWN"
                color: Colors.white
                font.pixelSize: root.wideLayout ? 14 : 11
                wrapMode: Text.Wrap
            }
        }
    }
}
