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
        spacing: 4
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
            width: parent.width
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
        GohuText {
            width: parent.width
            text: root.selfView ? "TOMOGRAPH // ACTIVITY BANK" : root.detailView ? "KILL STORE // SELECTED DETAIL HISTORIES" : "KILL STORE // MINI HISTORY BANK"
            color: Colors.orange
            font.pixelSize: 12
        }
        Row {
            width: parent.width
            height: 26
            spacing: 5
            ActionButton {
                width: 136; height: 26
                label: "READ ACCOUNTING"
                accentColor: Colors.orange
                acceptedButtons: Qt.LeftButton
                onLeftClicked: root.refresh()
            }
            GohuText {
                width: Math.max(0,parent.width-141)
                height: 26
                text: root.selfView ? root.selfSnapshot.status.toUpperCase() + (root.selfReadTime ? " // "+root.selfReadTime : "") : root.detailView ? root.detailSnapshot.status.toUpperCase() + (root.detailReadTime ? " // "+root.detailReadTime : "") : root.snapshot.status.toUpperCase() + (root.readTime ? " // "+root.readTime : "")
                color: Colors.white
                font.pixelSize: 10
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
                spacing: 5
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
                            font.pixelSize: 12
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
                            font.pixelSize: 10
                            wrapMode: Text.Wrap
                        }
                    }
                }
                Repeater {
                    model: [
                        ["PROCESS RECORDS","processRecords",Colors.magenta],
                        ["DISCONTINUOUS RECORDS","discontinuousRecords",Colors.orange],
                        ["FAVORITE RECORDS","favoriteRecords",Colors.magenta],
                        ["NUMERIC BUFFERS","numericBuffers",Colors.cyan],
                        ["OBSERVATION BUFFERS","observationBuffers",Colors.cyan],
                        ["RETAINED OBJECTS","retainedObservationObjects",Colors.magenta]
                    ]
                    delegate: Row {
                        required property var modelData
                        width: contents.width
                        GohuText {
                            width: parent.width*0.65
                            text: modelData[0]
                            color: modelData[2]
                            font.pixelSize: 11
                        }
                        GohuText {
                            width: parent.width*0.35
                            text: root.usage ? String(root.usage[modelData[1]]) : "--"
                            color: modelData[2]
                            font.pixelSize: 12
                            horizontalAlignment: Text.AlignRight
                        }
                    }
                }
                GohuText {
                    width: parent.width
                    text: "HEAP BYTES // UNKNOWN"
                    color: Colors.white
                    font.pixelSize: 12
                }
                GohuText {
                    width: parent.width
                    text: "MANUAL SNAPSHOT // STRUCTURAL COUNTS, NOT RAM OR CPU USAGE"
                    color: Colors.white
                    font.pixelSize: 10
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
            visible: root.selfView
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
                            font.pixelSize: 11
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
                Repeater {
                    model: [
                        ["TOTAL RECORDED","totalRecorded",Colors.cyan],
                        ["OVERWRITTEN EVENTS","overwrittenEvents",Colors.orange],
                        ["OBSERVED CHANNELS","observedChannels",Colors.magenta]
                    ]
                    delegate: Row {
                        required property var modelData
                        width: selfContents.width
                        GohuText {
                            width: parent.width*0.65
                            text: modelData[0]
                            color: modelData[2]
                            font.pixelSize: 11
                        }
                        GohuText {
                            width: parent.width*0.35
                            text: root.selfUsage ? String(root.selfUsage[modelData[1]]) : "--"
                            color: modelData[2]
                            font.pixelSize: 12
                            horizontalAlignment: Text.AlignRight
                        }
                    }
                }
                GohuText {
                    width: parent.width
                    text: "HEAP BYTES // UNKNOWN"
                    color: Colors.white
                    font.pixelSize: 12
                }
                GohuText {
                    width: parent.width
                    text: "OBSERVATION INTERVAL"
                    color: Colors.magenta
                    font.pixelSize: 12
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
                    text: "BASELINE // "+(root.selfBaselineTime||"NOT SET")
                    color: Colors.cyan
                    font.pixelSize: 11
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
                    font.pixelSize: 11
                    wrapMode: Text.Wrap
                }
                Repeater {
                    model: root.selfIntervalReport && root.selfIntervalReport.status==="observed" ? root.selfIntervalReport.rows : []
                    delegate: Column {
                        id: intervalRow
                        required property var modelData
                        width: selfContents.width
                        spacing: 2
                        GohuText {
                            width: parent.width
                            text: ({"reportTiming":"REPORT HANDLER","readTiming":"SELF REPORT BUILD","projectionTiming":"TIMELINE PROJECTION","frameTiming":"GRAPH FRAME BUILD","paintTiming":"EXPLICIT TRACE PAINT"})[intervalRow.modelData.id]
                            color: Colors.magenta
                            font.pixelSize: 11
                            wrapMode: Text.Wrap
                        }
                        GohuText {
                            width: parent.width
                            text: "TOTAL "+(intervalRow.modelData.totalMs===null?"--":intervalRow.modelData.totalMs)+" ms / TIMED "+(intervalRow.modelData.count===null?"--":intervalRow.modelData.count)+" / CLOCK REJECTS "+(intervalRow.modelData.clockRejects===null?"--":intervalRow.modelData.clockRejects)+" / CALLS/s "+(intervalRow.modelData.rate===null?"--":intervalRow.modelData.rate.toFixed(2))
                            color: Colors.white
                            font.pixelSize: 11
                            wrapMode: Text.Wrap
                        }
                    }
                }
                GohuText {
                    width: parent.width
                    text: "MANUAL WINDOW // BASELINE SURVIVES VIEW CHANGES; INCLUDES TRANSITIONS AND PRIOR COMPLETED READS. TIMINGS MAY OVERLAP, NOT CPU TIME."
                    color: Colors.white
                    font.pixelSize: 10
                    wrapMode: Text.Wrap
                }
                GohuText {
                    width: parent.width
                    text: "OBSERVATION OVERHEAD // OWNER LIFETIME"
                    color: Colors.magenta
                    font.pixelSize: 11
                    wrapMode: Text.Wrap
                }
                Repeater {
                    model: ["reports","accepted","ignored","reads"]
                    delegate: GohuText {
                        required property string modelData
                        width: selfContents.width
                        readonly property var evidence: root.selfUsage ? root.selfUsage.observation : null
                        text: (modelData==="reads"?"PREVIOUS SELF READS":modelData.toUpperCase())+" // "+(evidence?evidence[modelData]:"--")
                        color: Colors.cyan
                        font.pixelSize: 11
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
                        width: selfContents.width
                        spacing: 2
                        GohuText {
                            width: parent.width
                            text: ({"reportTiming":"REPORT HANDLER","readTiming":"SELF REPORT BUILD","projectionTiming":"TIMELINE PROJECTION","frameTiming":"GRAPH FRAME BUILD","paintTiming":"EXPLICIT TRACE PAINT"})[timingRow.modelData]+" // LAST "+(!timingRow.timing||timingRow.timing.lastMs===null?"--":timingRow.timing.lastMs)+" / AVG "+(timingRow.timing&&timingRow.timing.count?(timingRow.timing.totalMs/timingRow.timing.count).toFixed(1):"--")+" / MAX "+(!timingRow.timing||timingRow.timing.maxMs===null?"--":timingRow.timing.maxMs)+" ms"
                            color: Colors.white
                            font.pixelSize: 11
                            wrapMode: Text.Wrap
                        }
                        GohuText {
                            width: parent.width
                            text: "TOTAL "+(!timingRow.timing||!timingRow.timing.count?"--":timingRow.timing.totalMs)+" ms / TIMED "+(timingRow.timing?timingRow.timing.count:"--")+" / CLOCK REJECTS "+(timingRow.timing?timingRow.timing.clockRejects:"--")
                            color: Colors.white
                            font.pixelSize: 10
                            wrapMode: Text.Wrap
                        }
                    }
                }
                GohuText {
                    width: parent.width
                    text: "WALL-CLOCK ESTIMATES // PREVIOUS COMPLETED SELF READS ONLY; TRACE PAINT IS JS DRAW COMMAND TIME, NOT GPU OR COMPOSITOR TIME; OTHER PANELS EXCLUDED"
                    color: Colors.white
                    font.pixelSize: 10
                    wrapMode: Text.Wrap
                }
                GohuText {
                    width: parent.width
                    text: "SESSION-LOCAL BANK ONLY // NOT TOTAL WIDGET MEMORY"
                    color: Colors.white
                    font.pixelSize: 10
                    wrapMode: Text.Wrap
                }
            }
        }
    }
}
