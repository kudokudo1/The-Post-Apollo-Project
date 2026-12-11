import QtQuick
import QtQuick.Effects
import "../components"
import "../services/tomograph/ActivityHistory.js" as History
import "appcontrol"
import "../services/system"
import Qt5Compat.GraphicalEffects

// Display clock only: never samples or activates a monitored owner.
Item {
    id: root
    property var bank: null
    property var presentationAccounting: null
    function measurePresentation(kind, startedMs) {
        const a=presentationAccounting;
        if(a) History.accountElapsed(a[kind],startedMs,Date.now());
    }
    property double revision: 0
    property string filter: "ALL"
    property double selectedSequence: 0
    property double nowMs: Date.now()
    property int windowMs: 60000
    signal eventRequested(double sequence)
    GraphHistory { id: graphGeometry }
    readonly property var model: {
        const observedRevision = revision;
        // Read the live clock on report arrival as well as display ticks.
        // A newly received report must not be rejected as future-dated
        // merely because the display clock has not ticked yet.
        const displayTick = nowMs;
        const startedMs=Date.now();
        try { return History.timeHistory(bank,filter,Date.now(),windowMs); }
        finally { measurePresentation("projectionTiming",startedMs); }
    }
    readonly property var channelIds: History.channelIds(filter)
    Timer {
        interval: 1000
        repeat: true
        running: root.visible
        onTriggered: root.nowMs = Date.now()
    }
    Row {
        id: range
        width: parent.width
        height: 25
        spacing: 4
        Repeater {
            model: [{label:"1 MIN",ms:60000},{label:"5 MIN",ms:300000},{label:"15 MIN",ms:900000}]
            delegate: ActionButton {
                required property var modelData
                width: Math.max(0,(range.width-8)/3)
                height: range.height
                label: modelData.label
                selected: root.windowMs===modelData.ms
                onLeftClicked: {root.nowMs=Date.now();root.windowMs=modelData.ms;}
            }
        }
    }
    GohuText {
        id: legend
        anchors.top: range.bottom
        width: parent.width
        height: 29
        text: root.model.clockDiscontinuity ? "CLOCK CHANGED // NEW EPOCH" : "LAST REPORTED // NOT CPU USAGE"
        color: root.model.clockDiscontinuity ? Colors.yellow : Colors.cyan
        font.pixelSize: 10
        wrapMode: Text.Wrap
    }
    GohuText {
        id: axis
        anchors.bottom: parent.bottom
        width: parent.width
        height: 14
        font.pixelSize: 10
        color: Colors.white
        text: new Date(root.model.start).toLocaleTimeString()+"  →  NOW"
        elide: Text.ElideRight
    }
    NeonScrollPaneV2 {
        anchors.top: legend.bottom
        anchors.bottom: axis.top
        width: parent.width
        contentExtent: rows.implicitHeight
        Column {
            id: rows
            width: Math.max(0,parent.width-22)
            spacing: 3
            Repeater {
                model: root.channelIds
                delegate: Item {
                    id: track
                    required property string modelData
                    readonly property var channel: History.graphTrack(root.model,modelData)
                    width: rows.width
                    height: 90
                    readonly property color accent: track.channel.segments.length && typeof track.channel.segments[track.channel.segments.length-1].value === "boolean" ? Colors.magenta : Colors.cyan
                    GohuText {
                        id: title
                        anchors.top: parent.top
                        width: parent.width
                        text: History.channelLabel(track.modelData) + " HISTORY  " + (track.channel.segments.length ? String(track.channel.segments[track.channel.segments.length-1].value) || "NO ISSUE" : "UNKNOWN")
                        font.pixelSize: 12
                        color: track.accent
                        elide: Text.ElideRight
                        layer.enabled: true
                        layer.effect: DropShadow {
                            radius: 5; samples: 5; opacity: 0.34
                            color: track.accent; transparentBorder: true
                        }
                    }
                    Rectangle {
                        anchors.top: title.bottom
                        anchors.topMargin: 5
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        color: Colors.black
                        border.width: 1
                        border.color: track.accent
                        RectangularShadow {
                            anchors.fill: parent
                            anchors.margins: -4
                            spread: 3
                            z: -1
                            opacity: 0.30
                            color: track.accent
                        }
                        ProcessMiniGraph {
                            id: rail
                            anchors.fill: parent
                            anchors.margins: 4
                            geometry: graphGeometry
                            explicitTimeMode: true
                            explicitPaintFrame: {
                                const startedMs=Date.now();
                                try { return History.paintFrame(root.model,track.modelData,width,height,root.selectedSequence); }
                                finally { root.measurePresentation("frameTiming",startedMs); }
                            }
                            explicitPaintObserver: function(startedMs) { root.measurePresentation("paintTiming",startedMs); }
                            accent: track.accent
                            readHistory: function() { return []; }
                            readMetricHistory: function(key) { return []; }
                            metricRange: function(key) { return 1; }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: mouse => {
                                    if(width<=0)return;
                                    const seq=History.timePick(root.model,track.modelData,mouse.x/width,6/width);
                                    if(seq)root.eventRequested(seq);
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
