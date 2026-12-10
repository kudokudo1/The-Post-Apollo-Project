import QtQuick
import "../components"
import "../services/tomograph/ActivityHistory.js" as History
import "appcontrol/GraphTracePaint.js" as TracePaint

// Display clock only: never samples or activates a monitored owner.
Item {
    id: root
    property var bank: null
    property double revision: 0
    property string filter: "ALL"
    property double selectedSequence: 0
    property double nowMs: Date.now()
    property int windowMs: 60000
    signal eventRequested(double sequence)
    readonly property var model: {
        const observedRevision = revision;
        // Read the live clock on report arrival as well as display ticks.
        // A newly received report must not be rejected as future-dated
        // merely because the display clock has not ticked yet.
        const displayTick = nowMs;
        return History.timeHistory(bank,filter,Date.now(),windowMs);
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
                    height: 65
                    GohuText {
                        width: parent.width
                        height: 15
                        text: History.channelLabel(track.modelData) + " // " + (track.channel.segments.length ? String(track.channel.segments[track.channel.segments.length-1].value) || "NO ISSUE" : "UNKNOWN")
                        font.pixelSize: 10
                        color: Colors.magenta
                        elide: Text.ElideRight
                    }
                    // Keep the grid and unknown baseline in the scene graph;
                    // the trace canvas never clears these stationary elements.
                    Item {
                        y: 16
                        width: parent.width
                        height: 46
                        Repeater {
                            model: 3
                            delegate: Rectangle {
                                required property int index
                                y: parent.height*(index+1)/4
                                width: parent.width
                                height: 1
                                color: Colors.cyan
                                opacity: 0.13
                            }
                        }
                        Repeater {
                            model: Math.ceil(parent.width/7)
                            delegate: Rectangle {
                                required property int index
                                x: index*7
                                y: parent.height/2
                                width: 3
                                height: 1
                                color: "#555555"
                            }
                        }
                    }
                    Canvas {
                        id: rail
                        y: 16
                        width: parent.width
                        height: 46
                        renderTarget: Canvas.Image
                        renderStrategy: Canvas.Immediate
                        antialiasing: true
                        // Publish one coherent frame. Identical geometry does
                        // not invalidate the canvas (including unknown tracks).
                        readonly property string frame: History.paintFrame(root.model, track.modelData,
                            width,height,root.selectedSequence)
                        onFrameChanged: if(available) requestPaint()
                        onAvailableChanged: if(available) requestPaint()
                        onWidthChanged: if(available) requestPaint()
                        onHeightChanged: if(available) requestPaint()
                        onPaint: {
                            const c=getContext("2d");
                            if(!c)return;
                            const snapshot=JSON.parse(frame);
                            c.reset();c.clearRect(0,0,width,height);
                            for(const run of snapshot.runs){
                                const color=run.value===false?"#888888":run.value===true?Colors.magenta:Colors.cyan;
                                TracePaint.drawSegments(c,run.points,color,6,2,0.20);
                            }
                            for(const mark of snapshot.marks){
                                c.fillStyle=mark.selected?Colors.yellow:Colors.white;
                                c.fillRect(mark.x,2,1,16);
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: mouse => {
                                if(width<=0||!track.modelData)return;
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
