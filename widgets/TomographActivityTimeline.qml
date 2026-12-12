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
    property string requestedChannel: ""
    property bool showAllChannels: false
    readonly property string selectedChannel: History.selectedChannel(channelIds,requestedChannel)
    readonly property var displayedChannels: History.displayChannels(channelIds,requestedChannel,showAllChannels)
    function stepChannel(direction) {
        const index=channelIds.indexOf(selectedChannel);
        if(index>=0 && index+direction>=0 && index+direction<channelIds.length)
            requestedChannel=channelIds[index+direction];
    }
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
    Row {
        id: channelMode
        anchors.top: range.bottom
        anchors.topMargin: 4
        width: parent.width
        height: 26
        spacing: 4
        ActionButton {
            width: (parent.width-4)/2; height: parent.height
            label: "SELECTED"
            selected: !root.showAllChannels
            onLeftClicked: root.showAllChannels=false
        }
        ActionButton {
            width: (parent.width-4)/2; height: parent.height
            label: "ALL ("+root.channelIds.length+")"
            selected: root.showAllChannels
            onLeftClicked: root.showAllChannels=true
        }
    }
    Row {
        id: channelPicker
        anchors.top: channelMode.bottom
        anchors.topMargin: root.showAllChannels ? 0 : 4
        width: parent.width
        height: root.showAllChannels ? 0 : 30
        visible: !root.showAllChannels
        spacing: 4
        ActionButton {
            width: 28; height: parent.height
            label: "<"
            available: root.channelIds.indexOf(root.selectedChannel)>0
            onLeftClicked: root.stepChannel(-1)
        }
        GohuText {
            width: Math.max(0,parent.width-64)
            height: parent.height
            text: root.selectedChannel ? (root.channelIds.indexOf(root.selectedChannel)+1)+"/"+root.channelIds.length+"  "+History.channelLabel(root.selectedChannel) : "NO CHANNEL"
            color: Colors.white
            font.pixelSize: 11
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            wrapMode: Text.Wrap
        }
        ActionButton {
            width: 28; height: parent.height
            label: ">"
            available: root.channelIds.indexOf(root.selectedChannel)<root.channelIds.length-1
            onLeftClicked: root.stepChannel(1)
        }
    }
    GohuText {
        id: legend
        anchors.top: channelPicker.bottom
        anchors.topMargin: 4
        width: parent.width
        height: implicitHeight+6
        text: (root.model.clockDiscontinuity ? "Clock changed; earlier epoch excluded. " : "")+(root.showAllChannels ? "Reported states and counts, not CPU usage." : History.channelDescription(root.selectedChannel))
        color: Colors.white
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
        id: graphScroll
        anchors.top: legend.bottom
        anchors.bottom: axis.top
        width: parent.width
        contentExtent: rows.implicitHeight
        Column {
            id: rows
            width: Math.max(0,parent.width-22)
            spacing: 3
            Repeater {
                model: root.displayedChannels
                delegate: Item {
                    id: track
                    required property string modelData
                    readonly property var channel: History.graphTrack(root.model,modelData)
                    width: rows.width
                    height: root.showAllChannels ? 116 : Math.max(130,graphScroll.height-4)
                    readonly property color accent: Colors.cyan
                    GohuText {
                        id: title
                        anchors.top: parent.top
                        width: parent.width
                        text: History.channelLabel(track.modelData)
                        font.pixelSize: 12
                        color: track.accent
                        elide: Text.ElideRight
                        layer.enabled: true
                        layer.effect: DropShadow {
                            radius: 5; samples: 5; opacity: 0.34
                            color: track.accent; transparentBorder: true
                        }
                    }
                    GohuText {
                        id: valueReadout
                        anchors.top: title.bottom
                        width: parent.width
                        text: History.channelValueText(track.modelData,track.channel.segments.length ? track.channel.segments[track.channel.segments.length-1].value : null)
                        color: Colors.white
                        font.pixelSize: 11
                        wrapMode: Text.Wrap
                    }
                    Rectangle {
                        anchors.top: valueReadout.bottom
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
