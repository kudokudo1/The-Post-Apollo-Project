import QtQuick
import QtQuick.Effects
import "../../components"
import "NoteKnowledgeGraphPolicy.js" as GraphPolicy

// A view of confirmed note metadata; no storage or link editing here.
Item {
    id: graph
    property var notes: []
    property bool canOpen: false
    property bool partialGraph: false
    property string selectedId: ""
    readonly property var projection: partialGraph ? GraphPolicy.project(notes,true) : GraphPolicy.project(notes)
    readonly property var selected: projection.nodes.find(function(n){return n.id===selectedId;}) || null
    readonly property int outgoing: projection.edges.filter(function(e){return e.from===selectedId;}).length
    readonly property int incoming: projection.edges.filter(function(e){return e.to===selectedId;}).length
    signal openRequested(string id)

    function selectNode(id, reveal) {
        selectedId = id;
        if (reveal && selected) {
            viewport.contentX = Math.max(0,Math.min(viewport.contentWidth-viewport.width,
                selected.x+plot.offsetX-viewport.width/2));
            viewport.contentY = Math.max(0,Math.min(viewport.contentHeight-viewport.height,
                selected.y+plot.offsetY-viewport.height/2));
        }
    }
    onProjectionChanged: {
        if (!selected) selectedId = "";
    }

    Row {
        id: legend
        anchors.top: parent.top
        width: parent.width
        height: 24
        spacing: 6
        GohuText { id: glowLabel1; layer.enabled: glowLabel1.visible && glowLabel1.width > 0 && glowLabel1.height > 0 && glowLabel1.width <= 1024 && glowLabel1.height <= 512; layer.effect: MultiEffect { shadowEnabled: true; shadowColor: glowLabel1.color === Colors.white ? Colors.cyan : glowLabel1.color; shadowOpacity: 0.84; shadowBlur: 0.5; shadowHorizontalOffset: 0; shadowVerticalOffset: 0 }

            width: Math.max(0,parent.width-110)
            height: parent.height
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            text: "✦ NOTE  ★ FAVORITE // " + graph.projection.nodes.length + " / " + graph.projection.edges.length + " LINKS" + (graph.partialGraph ? " // PAGE ONLY / "+(graph.projection.omitted||0)+" OUTSIDE" : "")
            color: Colors.cyan
            font.pixelSize: 11
        }
        ActionButton {
            contentGlowRadius: VisualLanguage.textHashRadius
            contentGlowSamples: VisualLanguage.textHashSamples
            contentGlowIdleOpacity: VisualLanguage.textHashOpacity
            contentGlowHoverOpacity: VisualLanguage.textHashOpacity
            width: 48; height: parent.height
            label: "PREV"
            labelPixelSize: 9
            available: graph.projection.nodes.length>0
            onLeftClicked: graph.selectNode(GraphPolicy.step(graph.projection.nodes,graph.selectedId,-1),true)
        }
        ActionButton {
            contentGlowRadius: VisualLanguage.textHashRadius
            contentGlowSamples: VisualLanguage.textHashSamples
            contentGlowIdleOpacity: VisualLanguage.textHashOpacity
            contentGlowHoverOpacity: VisualLanguage.textHashOpacity
            width: 48; height: parent.height
            label: "NEXT"
            labelPixelSize: 9
            available: graph.projection.nodes.length>0
            onLeftClicked: graph.selectNode(GraphPolicy.step(graph.projection.nodes,graph.selectedId,1),true)
        }
    }

    Rectangle {
        anchors.top: legend.bottom
        anchors.bottom: details.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 3
        color: Colors.black
        border.color: Colors.cyan
        border.width: 1
        clip: true
        Flickable {
            id: viewport
            anchors.fill: parent
            anchors.margins: 2
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            contentWidth: plot.width
            contentHeight: plot.height
            Canvas {
                id: plot
                width: Math.max(viewport.width,graph.projection.size)
                height: Math.max(viewport.height,graph.projection.size)
                readonly property real offsetX: (width-graph.projection.size)/2
                readonly property real offsetY: (height-graph.projection.size)/2
                property var projected: graph.projection
                property string selection: graph.selectedId
                onProjectedChanged: requestPaint()
                onSelectionChanged: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onAvailableChanged: { if (available) requestPaint(); }
                onPaint: {
                    const ctx=getContext("2d");
                    ctx.clearRect(0,0,width,height);
                    ctx.save();
                    ctx.translate(offsetX,offsetY);
                    // Offset reciprocal arrows to opposite sides of their shared line.
                    for (let i=0;i<projected.edges.length;i++) {
                        const e=projected.edges[i];
                        const dx=e.x2-e.x1, dy=e.y2-e.y1, len=Math.sqrt(dx*dx+dy*dy);
                        if (len<1) continue;
                        const ux=dx/len, uy=dy/len, side=3;
                        const sx=e.x1+ux*17-uy*side, sy=e.y1+uy*17+ux*side;
                        const tx=e.x2-ux*17-uy*side, ty=e.y2-uy*17+ux*side;
                        const outgoing=e.from===selection, incoming=e.to===selection;
                        ctx.strokeStyle=outgoing?Colors.cyan:incoming?Colors.magenta:Colors.white;
                        ctx.globalAlpha=outgoing||incoming?0.95:0.20;
                        ctx.lineWidth=outgoing||incoming?2:1;
                        ctx.beginPath();ctx.moveTo(sx,sy);ctx.lineTo(tx,ty);
                        ctx.moveTo(tx-ux*7+uy*4,ty-uy*7-ux*4);ctx.lineTo(tx,ty);
                        ctx.lineTo(tx-ux*7-uy*4,ty-uy*7+ux*4);ctx.stroke();
                    }
                    for (let j=0;j<projected.nodes.length;j++) {
                        const n=projected.nodes[j], active=n.id===selection;
                        const vertices=GraphPolicy.starVertices(n.points,n.points===5?15:12);
                        ctx.globalAlpha=1;
                        ctx.beginPath();
                        for (let k=0;k<vertices.length;k++) {
                            const v=vertices[k];
                            if (k===0) ctx.moveTo(n.x+v.x,n.y+v.y);
                            else ctx.lineTo(n.x+v.x,n.y+v.y);
                        }
                        ctx.closePath();
                        ctx.fillStyle=n.points===5?Colors.yellow:Colors.white;
                        ctx.shadowColor=n.points===5?Colors.orange:Colors.cyan;
                        ctx.shadowBlur=7;
                        ctx.fill();
                        ctx.shadowBlur=0;
                        if (active) {ctx.strokeStyle=Colors.cyan;ctx.lineWidth=2;ctx.stroke();}
                        if (active || projected.nodes.length<=12) {
                            ctx.fillStyle=active?Colors.cyan:Colors.white;
                            ctx.font="11px sans-serif";ctx.textAlign="center";
                            ctx.fillText(n.title.length>16?n.title.slice(0,15)+"…":n.title,n.x,n.y+27);
                        }
                    }
                    ctx.restore();
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: function(mouse) {
                        graph.selectNode(GraphPolicy.hit(plot.projected.nodes,mouse.x-plot.offsetX,mouse.y-plot.offsetY),false);
                    }
                }
            }
        }
        GohuText { id: glowLabel2; layer.enabled: glowLabel2.visible && glowLabel2.width > 0 && glowLabel2.height > 0 && glowLabel2.width <= 1024 && glowLabel2.height <= 512; layer.effect: MultiEffect { shadowEnabled: true; shadowColor: glowLabel2.color === Colors.white ? Colors.cyan : glowLabel2.color; shadowOpacity: 0.84; shadowBlur: 0.5; shadowHorizontalOffset: 0; shadowVerticalOffset: 0 }

            anchors.centerIn: parent
            visible: graph.projection.nodes.length===0
            text: "NO CONFIRMED NOTES"
            color: Colors.orange
            font.pixelSize: 11
        }
    }

    Row {
        id: details
        anchors.bottom: parent.bottom
        width: parent.width
        height: 43
        spacing: 4
        Column {
            width: Math.max(0,parent.width-68)
            GohuText { id: glowLabel3; layer.enabled: glowLabel3.visible && glowLabel3.width > 0 && glowLabel3.height > 0 && glowLabel3.width <= 1024 && glowLabel3.height <= 512; layer.effect: MultiEffect { shadowEnabled: true; shadowColor: glowLabel3.color === Colors.white ? Colors.cyan : glowLabel3.color; shadowOpacity: 0.84; shadowBlur: 0.5; shadowHorizontalOffset: 0; shadowVerticalOffset: 0 }

                width: parent.width
                text: graph.selected ? (graph.selected.points===5?"★ ":"✦ ")+graph.selected.title : "SELECT A STAR"
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Colors.white
                font.pixelSize: 12
            }
            GohuText { id: glowLabel4; layer.enabled: glowLabel4.visible && glowLabel4.width > 0 && glowLabel4.height > 0 && glowLabel4.width <= 1024 && glowLabel4.height <= 512; layer.effect: MultiEffect { shadowEnabled: true; shadowColor: glowLabel4.color === Colors.white ? Colors.cyan : glowLabel4.color; shadowOpacity: 0.84; shadowBlur: 0.5; shadowHorizontalOffset: 0; shadowVerticalOffset: 0 }

                width: parent.width
                text: graph.selected ? (graph.partialGraph?"PAGE // ":"")+"OUT "+graph.outgoing+" // BACKLINKS "+graph.incoming : "DRAG TO PAN // SELECT THEN OPEN"
                color: Colors.cyan
                font.pixelSize: 10
                elide: Text.ElideRight
            }
        }
        ActionButton {
            contentGlowRadius: VisualLanguage.textHashRadius
            contentGlowSamples: VisualLanguage.textHashSamples
            contentGlowIdleOpacity: VisualLanguage.textHashOpacity
            contentGlowHoverOpacity: VisualLanguage.textHashOpacity
            width: 64; height: 30
            label: "OPEN"
            accentColor: Colors.green
            available: graph.canOpen && graph.selected !== null
            onLeftClicked: { if (graph.canOpen && graph.selected) graph.openRequested(graph.selected.id); }
        }
    }
}
