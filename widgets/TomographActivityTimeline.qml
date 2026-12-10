import QtQuick
import "../components"
import "../services/tomograph/ActivityHistory.js" as History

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
        return History.timeHistory(bank,filter,nowMs,windowMs);
    }
    readonly property var tracks: History.timeTracks(model)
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
                model: root.tracks
                delegate: Item {
                    id: track
                    required property var modelData
                    width: rows.width
                    height: 39
                    GohuText {
                        width: parent.width
                        height: 15
                        text: track.modelData.id ? History.channelLabel(track.modelData.id) : track.modelData.lane+" // UNKNOWN"
                        font.pixelSize: 10
                        color: Colors.magenta
                        elide: Text.ElideRight
                    }
                    Canvas {
                        id: rail
                        y: 16
                        width: parent.width
                        height: 20
                        onAvailableChanged: if(available) requestPaint()
                        onWidthChanged: requestPaint()
                        Connections {
                            target: root
                            function onModelChanged() { rail.requestPaint() }
                            function onSelectedSequenceChanged() { rail.requestPaint() }
                        }
                        Connections {
                            target: track
                            function onModelDataChanged() { rail.requestPaint() }
                        }
                        onPaint: {
                            const c=getContext("2d");
                            c.reset();c.clearRect(0,0,width,height);
                            const span=root.model.end-root.model.start;
                            if(span<=0||width<=0)return;
                            const x=t=>Math.max(0,Math.min(width,(t-root.model.start)/span*width));
                            c.strokeStyle="#555555";
                            for(let i=0;i<width;i+=7)c.fillStyle="#555555",c.fillRect(i,9,3,1);
                            for(const seg of track.modelData.segments){
                                const a=x(seg.from),b=x(seg.to);
                                c.fillStyle=seg.value===false?"#888888":seg.value===true?Colors.magenta:Colors.cyan;
                                c.fillRect(a,seg.value===false?12:5,Math.max(1,b-a),seg.value===false?2:5);
                            }
                            for(const mark of root.model.marks){
                                if(mark.id!==track.modelData.id)continue;
                                c.fillStyle=mark.sequence===root.selectedSequence?Colors.yellow:Colors.white;
                                c.fillRect(Math.min(width-1,x(mark.atMs)),2,1,16);
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: mouse => {
                                if(width<=0||!track.modelData.id)return;
                                const seq=History.timePick(root.model,track.modelData.id,mouse.x/width,6/width);
                                if(seq)root.eventRequested(seq);
                            }
                        }
                    }
                }
            }
        }
    }
}
