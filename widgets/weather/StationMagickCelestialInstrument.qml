import QtQuick
import QtQuick.Effects
import "../../components"
import "StationMagickCelestialVisualPolicy.js" as Celestial
import "StationMagickZodiacVectorPolicy.js" as ZodiacVector
import "StationMagickRetrogradeLanePolicy.js" as Retrograde
import "StationMagickAspectMatrixPolicy.js" as Matrix
import "StationMagickEpochComparePolicy.js" as Epoch

// M5 // Standalone, source-fed celestial instrument. No self-owned provider,
// ephemeris download, timer, location lookup, journal, or page navigation.
// The Station owner can mount this *after* an M4 JSON transport is approved.
Rectangle {
    id: instrument
    width: 640
    height: 470
    color: Colors.black
    border.width: 1
    border.color: Colors.magenta
    clip: true

    // M4 production JSON; a missing or unverified payload stays unavailable.
    property var visualData: null
    property string mode: "wheel"
    property string aspectPresentation: "curve" // M6b secondary ASPECTS view
    // M6c // Two measured source timestamps, not a natal event or stored chart.
    property string zodiacPresentation: "wheel"
    property int referenceIndex: -1 // -1 = first source UTC sample
    readonly property var epochComparison: Epoch.build(
        graphModel,visualData,referenceIndex,focusIndex)
    property int inspectedAspectRow: 0
    // V4g // Compact NETWORK retains CHORDS/DEPTH across visits to HELIO.
    property string networkMode: "chords"
    // M30-C: same verified visual renderer, but hide only the detailed
    // timeline/inspector controls when mounted in the overview hero.
    property bool compactMode: false
    // M30-G // Full HELIO projection controls are opt-in only on the
    // dedicated ASTROLOGY screen, never in the smaller OVERVIEW preview.
    property bool showCompactHelioControls: false
    property string selectedBody: ""
    property int lockedIndex: -1
    property int hoveredIndex: -1
    property real zoom: 1.0
    property real panPosition: 0.5
    property int eventOrdinal: -1
    // Visual-only neon styling; no extra ephemeris calls or animations.
    property bool neonEnabled: true

    readonly property var eventsInView: Celestial.visibleEvents(graphModel,viewWindow)
    readonly property var chosenEvent: Celestial.eventAt(graphModel,viewWindow,eventOrdinal)
    readonly property var timelineThumbFraction:
        Celestial.timelineHandleFraction(graphModel,viewWindow,focusIndex)

    function stepToEvent(direction) {
        const chosen=Celestial.stepEvent(graphModel,viewWindow,eventOrdinal,direction);
        if(!chosen)return false;
        instrument.eventOrdinal=chosen.ordinal;
        instrument.lockedIndex=chosen.sampleIndex;
        return true;
    }

    readonly property var graphModel: Celestial.model(visualData)
    readonly property var viewWindow: Celestial.windowFor(
        graphModel,zoom,panPosition)
    readonly property var aspectMatrix: Matrix.build(graphModel,visualData,
        viewWindow,focusIndex,compactMode ? 24 : 40)
    // The thumb and inspector always refer to a sample in the current
    // zoom/pan window, even when an earlier lock has moved off screen.
    readonly property int focusIndex: graphModel.ready
        ? Celestial.clamp(
            Celestial.selectedIndex(graphModel,lockedIndex,hoveredIndex),
            viewWindow.from,viewWindow.to)
        : -1
    readonly property var wheelPoints: Celestial.wheelPositions(
        graphModel,focusIndex)
    readonly property string focusBody: selectedBody !== "" &&
        graphModel.bodies.indexOf(selectedBody)>=0
        ? selectedBody : (graphModel.ready ? graphModel.bodies[0] : "")

    onVisualDataChanged: {
        instrument.lockedIndex=-1;
        instrument.hoveredIndex=-1;
        instrument.selectedBody="";
        instrument.zoom=1.0;
        instrument.panPosition=0.5;
        instrument.eventOrdinal=-1;
        instrument.referenceIndex=-1;
        eventTimelineCanvas.requestPaint();
    }
    onGraphModelChanged: graphCanvas.requestPaint()
    onAspectPresentationChanged: graphCanvas.requestPaint()
    onZodiacPresentationChanged: graphCanvas.requestPaint()
    onReferenceIndexChanged: graphCanvas.requestPaint()
    onInspectedAspectRowChanged: graphCanvas.requestPaint()
    onFocusIndexChanged: {
        graphCanvas.requestPaint();
        eventTimelineCanvas.requestPaint();
    }
    onModeChanged: {
        // A chart hover sample must not follow us into the wheel.
        instrument.hoveredIndex=-1;
        graphCanvas.requestPaint();
    }
    onViewWindowChanged: {
        instrument.eventOrdinal=-1;
        graphCanvas.requestPaint();
        eventTimelineCanvas.requestPaint();
    }
    onEventOrdinalChanged: {
        graphCanvas.requestPaint();
        eventTimelineCanvas.requestPaint();
    }
    onSelectedBodyChanged: graphCanvas.requestPaint()
    onWidthChanged: graphCanvas.requestPaint()
    onHeightChanged: graphCanvas.requestPaint()

    function neonStroke(ctx,color,width,blur) {
        ctx.save();
        ctx.strokeStyle=String(color);
        ctx.lineWidth=width;
        ctx.shadowColor=String(color);
        ctx.shadowBlur=instrument.neonEnabled ? blur : 0;
        ctx.shadowOffsetX=0;
        ctx.shadowOffsetY=0;
        ctx.stroke();
        ctx.restore();
    }
    function neonText(ctx,text,x,y,color,blur) {
        ctx.save();
        ctx.fillStyle=String(color);
        ctx.shadowColor=String(color);
        ctx.shadowBlur=instrument.neonEnabled ? blur : 0;
        ctx.shadowOffsetX=0;
        ctx.shadowOffsetY=0;
        ctx.fillText(text,x,y);
        ctx.restore();
    }
    function chartInk(i) {
        return [String(Colors.orange),String(Colors.cyan),
                String(Colors.magenta),String(Colors.yellow)][i%4];
    }
    // M5i // The Canvas cannot be trusted to draw missing-font Unicode
    // symbols in every Quickshell deployment. These are original 24-unit
    // vector outlines. They render even with no zodiac font installed.
    function paintZodiacVector(ctx,sign,x,y,color,isSelected) {
        const paths=ZodiacVector.strokesFor(sign);
        if(!paths.length)return;
        const visual=ZodiacVector.appearance(isSelected);
        ctx.save();
        // Dark contrast chip with glowing colored edge. 12 chips fit on the
        // compact wheel without depending on the desktop font stack.
        ctx.beginPath();
        ctx.arc(x,y,visual.chipRadius,0,2*Math.PI);
        ctx.fillStyle=String(Colors.dark);
        ctx.globalAlpha=visual.chipOpacity;
        ctx.fill();
        ctx.strokeStyle=String(color);
        ctx.globalAlpha=visual.edgeOpacity;
        ctx.lineWidth=visual.edgeWidth;
        ctx.shadowColor=String(color);
        ctx.shadowBlur=instrument.neonEnabled?visual.edgeGlow:0;
        ctx.stroke();
        ctx.shadowBlur=0;
        ctx.globalAlpha=1;

        ctx.translate(x,y);
        ctx.scale(visual.symbolScale,visual.symbolScale);
        ctx.translate(-12,-12);
        ctx.lineJoin="round";
        ctx.lineCap="round";
        for(let path of paths) {
            ctx.beginPath();
            for(let command of path) {
                if(command[0]==="M")ctx.moveTo(command[1],command[2]);
                else if(command[0]==="L")ctx.lineTo(command[1],command[2]);
                else if(command[0]==="Q")
                    ctx.quadraticCurveTo(command[1],command[2],command[3],command[4]);
                else if(command[0]==="C")
                    ctx.bezierCurveTo(command[1],command[2],command[3],command[4],
                                      command[5],command[6]);
                else if(command[0]==="Z")ctx.closePath();
            }
            // Shadow/contrast stroke + bright main stroke give legible signs
            // even when the wheel is only ~100px high.
            ctx.strokeStyle=String(Colors.black);
            ctx.lineWidth=visual.outlineWidth;
            ctx.shadowBlur=0;
            ctx.globalAlpha=1;
            ctx.stroke();
            ctx.strokeStyle=String(color);
            ctx.lineWidth=visual.inkWidth;
            ctx.globalAlpha=visual.inkOpacity;
            ctx.shadowColor=String(color);
            ctx.shadowBlur=instrument.neonEnabled?visual.inkGlow:0;
            ctx.stroke();
        }
        ctx.restore();
    }
    // M6c // Dual rings show separate, source-verified JPL samples at
    // two actual UTC epochs. Connectors merely pair the same body, they
    // are NOT trajectories or cross-epoch astrological aspects.
    function paintEpochCompare(ctx) {
        const w=graphCanvas.width,h=graphCanvas.height;
        const data=instrument.epochComparison;
        ctx.save();
        ctx.font="9px monospace";
        ctx.textAlign="left";
        ctx.fillStyle=String(Colors.yellow);
        ctx.fillText("TWO JPL UTC SNAPSHOTS // NOT NATAL",4,11,
                     Math.max(20,w-194));
        if(!data.ready){
            ctx.fillStyle=String(Colors.orange);
            ctx.fillText(data.reason,5,h/2,Math.max(20,w-10));
            ctx.restore();return;
        }
        const g=Epoch.geometry(w,h);
        if(!g){ctx.restore();return;}
        const refTime=Celestial.axisText(data.refMs);
        const nowTime=Celestial.axisText(data.nowMs);
        ctx.fillStyle=String(Colors.cyan);
        ctx.fillText("REF / OUTER",4,23);
        ctx.fillStyle=String(Colors.magenta);
        ctx.fillText("NOW / INNER",78,23);
        ctx.globalAlpha=0.6;
        ctx.strokeStyle=String(Colors.blue);
        ctx.lineWidth=1;
        for(let sign=0;sign<12;sign++){
            const radians=sign*Math.PI/6;
            const x1=g.cx+g.outer*Math.sin(radians);
            const y1=g.cy-g.outer*Math.cos(radians);
            ctx.beginPath();
            ctx.moveTo(g.cx,g.cy);
            ctx.lineTo(x1,y1);
            ctx.stroke();
        }
        for(const ring of [
            {r:g.outer,color:Colors.blue,width:1.4},
            {r:g.referenceRadius,color:Colors.cyan,width:1.4},
            {r:g.currentRadius,color:Colors.magenta,width:1.8}
        ]){
            ctx.beginPath();
            ctx.arc(g.cx,g.cy,ring.r,0,Math.PI*2);
            ctx.strokeStyle=String(ring.color);
            ctx.lineWidth=ring.width;
            ctx.globalAlpha=ring.r===g.outer?0.55:0.85;
            ctx.stroke();
        }
        // Use the existing font-independent zodiac vector glyphs.
        for(let sign=0;sign<12;sign++){
            const radians=(sign*30+15)*Math.PI/180;
            const radius=g.outer*1.12;
            const px=g.cx+radius*Math.sin(radians);
            const py=g.cy-radius*Math.cos(radians);
            const highlight=instrument.focusBody!=="" &&
                data.bodies.some(function(b){
                    return b.body===instrument.focusBody &&
                        Math.floor(b.nowLongitude/30)===sign;
                });
            instrument.paintZodiacVector(ctx,sign,px,py,
                Celestial.zodiacColor(sign),highlight);
        }
        for(let i=0;i<data.bodies.length;i++){
            const body=data.bodies[i];
            const ref=Epoch.point(body.refLongitude,g.cx,g.cy,
                                  g.referenceRadius);
            const now=Epoch.point(body.nowLongitude,g.cx,g.cy,
                                  g.currentRadius);
            if(!ref||!now)continue;
            const active=body.body===instrument.focusBody;
            const ink=String(body.color||Colors.cyan);
            ctx.beginPath();ctx.moveTo(ref.x,ref.y);
            ctx.lineTo(now.x,now.y);
            ctx.lineWidth=active?1.8:1;
            ctx.strokeStyle=ink;
            ctx.globalAlpha=active?0.8:0.38;
            ctx.stroke();
            // REF = hollow / NOW = filled. Both are actual source angles.
            ctx.beginPath();ctx.arc(ref.x,ref.y,active?5.7:4.7,
                                    0,Math.PI*2);
            ctx.fillStyle=String(Colors.dark);
            ctx.globalAlpha=1;
            ctx.fill();
            ctx.strokeStyle=ink;
            ctx.lineWidth=active?2.3:1.7;
            ctx.stroke();
            ctx.beginPath();ctx.arc(now.x,now.y,active?5.8:4.3,
                                    0,Math.PI*2);
            ctx.fillStyle=ink;
            ctx.globalAlpha=active?1:0.82;
            ctx.fill();
        }
        ctx.globalAlpha=1;
        ctx.font="9px monospace";
        if(g.spacious){
            const tx=g.inspectorX,available=Math.max(25,w-tx-6);
            ctx.fillStyle=String(Colors.cyan);
            ctx.fillText("REF "+refTime,tx,42,available);
            ctx.fillStyle=String(Colors.magenta);
            ctx.fillText("NOW "+nowTime,tx,56,available);
            ctx.fillStyle=String(Colors.yellow);
            ctx.fillText(data.refKind,tx,70,available);
            let y=86;
            const step=h>=180?27:19;
            for(let i=0;i<data.bodies.length;i++){
                if(y+step>h-26)break;
                const body=data.bodies[i];
                ctx.fillStyle=String(body.color||Colors.cyan);
                ctx.fillText(Celestial.shortBodyName(body.body),
                             tx,y,available);
                ctx.fillStyle=String(Colors.white);
                const sign=body.delta>0?"+":"";
                ctx.fillText("Δ REPORTED "+sign+body.delta.toFixed(2)+"°",
                             tx,y+11,available);
                y+=step;
            }
            if(data.pair && y+18<h-13){
                ctx.fillStyle=String(Colors.yellow);
                ctx.fillText("PAIR GAP: "+data.pair.refSeparation.toFixed(1)+
                    "° > "+data.pair.nowSeparation.toFixed(1)+"°",
                    tx,y+4,available);
            }
        }else{
            const body=data.bodies.find(function(item){
                return item.body===instrument.focusBody;
            })||data.bodies[0];
            ctx.textAlign="center";
            ctx.fillStyle=String(Colors.white);
            ctx.fillText(Celestial.shortBodyName(body.body)+
                " Δ "+(body.delta>0?"+":"")+body.delta.toFixed(2)+"°",
                g.cx,h-9,Math.max(20,w-10));
        }
        ctx.textAlign="left";
        ctx.font="9px monospace";
        ctx.fillStyle=String(Colors.orange);
        ctx.fillText("EPOCH FRAMES DIFFER // SNAPSHOT LINKS NOT ORBITS",
                     4,h-3,Math.max(20,w-8));
        ctx.restore();
    }

    function paintWheel(ctx) {
        const cx=graphCanvas.width/2,cy=graphCanvas.height/2;
        const radius=Math.max(30,Math.min(graphCanvas.width,
                                          graphCanvas.height)*0.36);
        ctx.save();
        ctx.strokeStyle=String(Colors.blue);
        ctx.globalAlpha=0.85;
        for (let ring=0;ring<3;ring++){
            ctx.beginPath();
            ctx.arc(cx,cy,radius*(1-ring*0.18),0,2*Math.PI);
            instrument.neonStroke(ctx,
                ring===0?Colors.cyan:Colors.blue,ring===0?1.5:1,7);
        }
        // Sector boundaries are at 0/30/60/... source-longitude degrees.
        // Symbols are in SECTOR CENTERS, not on boundaries. No font needed.
        for(let sign=0;sign<12;sign++){
            const theta=sign*Math.PI/6-Math.PI/2;
            const color=Celestial.zodiacColor(sign);
            ctx.globalAlpha=0.35;
            ctx.beginPath();
            ctx.moveTo(cx,cy);
            ctx.lineTo(cx+radius*Math.cos(theta),
                       cy+radius*Math.sin(theta));
            instrument.neonStroke(ctx,color,0.8,5);
        }
        const activePoint=instrument.wheelPoints.find(function(p){
            return p.body===instrument.focusBody;
        });
        const activeSign=activePoint
            ? Math.floor(activePoint.longitude_deg/30)%12 : -1;
        // Render the dimmer eleven first, then place the slightly
        // larger, brighter selected sign on top. No geometry is shifted.
        for(let sign=0;sign<12;sign++){
            if(sign===activeSign)continue;
            const at=ZodiacVector.sectorCenter(
                sign,graphCanvas.width,graphCanvas.height,radius);
            if(!at)continue;
            instrument.paintZodiacVector(ctx,sign,at.x,at.y,
                Celestial.zodiacColor(sign),false);
        }
        if(activeSign>=0){
            const at=ZodiacVector.sectorCenter(
                activeSign,graphCanvas.width,graphCanvas.height,radius);
            if(at)instrument.paintZodiacVector(ctx,activeSign,at.x,at.y,
                Celestial.zodiacColor(activeSign),true);
        }
        ctx.globalAlpha=1;
        ctx.font="10px monospace";
        instrument.neonText(ctx,"ECLIPTIC",cx-28,cy-7,Colors.magenta,7);
        instrument.neonText(ctx,"0° / TROPICAL",cx-36,cy+11,Colors.cyan,6);
        const positions=instrument.wheelPoints;
        const byBody={};
        for(let p=0;p<positions.length;p++)
            byBody[positions[p].body]=positions[p];
        for(let j=0;j<instrument.graphModel.relationships.length;j++){
            const pair=instrument.graphModel.relationships[j];
            if(!pair.samples[instrument.focusIndex].aspects.length)continue;
            const left=byBody[pair.bodies[0]],right=byBody[pair.bodies[1]];
            if(!left||!right)continue;
            const ra=left.longitude_deg*Math.PI/180;
            const rb=right.longitude_deg*Math.PI/180;
            ctx.beginPath();
            ctx.moveTo(cx+radius*Math.sin(ra),cy-radius*Math.cos(ra));
            ctx.lineTo(cx+radius*Math.sin(rb),cy-radius*Math.cos(rb));
            ctx.strokeStyle=String(Colors.magenta);
            ctx.globalAlpha=0.72;
            instrument.neonStroke(ctx,Colors.magenta,1.5,9);
        }
        ctx.globalAlpha=1;
        for(let k=0;k<positions.length;k++){
            const point=positions[k];
            const angle=point.longitude_deg*Math.PI/180;
            const x=cx+radius*Math.sin(angle),y=cy-radius*Math.cos(angle);
            ctx.beginPath();
            ctx.arc(x,y,point.body===instrument.focusBody?6.5:4.5,
                    0,2*Math.PI);
            ctx.fillStyle=point.color;
            ctx.shadowColor=point.color;
            ctx.shadowBlur=instrument.neonEnabled?11:0;
            ctx.fill();
            ctx.shadowBlur=0;
            ctx.strokeStyle=String(Colors.black);
            ctx.lineWidth=1;ctx.stroke();
            // Marker remains on its true ecliptic angle; text is offset
            // independently so neighboring planet names remain legible.
        }
        const labels=Celestial.wheelLabels(instrument.graphModel,
                         instrument.focusIndex,graphCanvas.width,graphCanvas.height);
        for(let l=0;l<labels.length;l++){
            const point=labels[l];
            ctx.beginPath();
            ctx.moveTo(point.pointX,point.pointY);
            ctx.lineTo(point.x,point.y-3);
            ctx.strokeStyle=point.color;
            ctx.globalAlpha=0.5;
            instrument.neonStroke(ctx,point.color,1,5);
            ctx.globalAlpha=1;
            ctx.font="10px monospace";
            instrument.neonText(ctx,point.label,point.x,point.y,
                                point.color,6);
        }
        ctx.restore();
    }
    function paintRelations(ctx) {
        const m=instrument.graphModel;
        const value=Celestial.relationAt(m,instrument.focusIndex);
        const width=graphCanvas.width,height=graphCanvas.height;
        ctx.save();
        ctx.font="10px monospace";
        ctx.textBaseline="alphabetic";
        ctx.fillStyle=String(Colors.magenta);
        ctx.fillText("RELATIONSHIP // ECLIPTIC LONGITUDE GAP",4,11);
        if(!value){
            ctx.fillStyle=String(Colors.orange);
            ctx.fillText("NO SOURCE PAIR IN THIS M4 DATA",8,height/2);
            ctx.restore();
            return;
        }
        // This arc is a 0-180° separation gauge, NOT an orbital map.
        // All reference ticks are traditional aspect angles.
        for(let i=0;i<=60;i++){
            const p=Celestial.relationArcPoint(i*3,width,height);
            if(i===0)ctx.beginPath();
            if(i===0)ctx.moveTo(p.x,p.y);
            else ctx.lineTo(p.x,p.y);
        }
        ctx.globalAlpha=0.9;
        instrument.neonStroke(ctx,Colors.blue,2,8);
        for(let i=0;i<=60;i++){
            const deg=i*value.separation_deg/60;
            const p=Celestial.relationArcPoint(deg,width,height);
            if(i===0)ctx.beginPath();
            if(i===0)ctx.moveTo(p.x,p.y);
            else ctx.lineTo(p.x,p.y);
        }
        ctx.globalAlpha=0.95;
        instrument.neonStroke(ctx,Colors.magenta,3,13);
        ctx.font="9px monospace";
        for(let guide of Celestial.ASPECT_GUIDES){
            const p=Celestial.relationArcPoint(guide.angle,width,height);
            const dx=(p.x-p.cx)/p.radius,dy=(p.y-p.cy)/p.radius;
            ctx.beginPath();
            ctx.moveTo(p.x-dx*5,p.y-dy*5);
            ctx.lineTo(p.x+dx*5,p.y+dy*5);
            ctx.globalAlpha=0.9;
            instrument.neonStroke(ctx,Colors.yellow,1,5);
            ctx.fillStyle=String(Colors.white);
            const px=Celestial.clamp(p.x-10,2,width-32);
            const py=Celestial.clamp(p.y+dy*13,22,height-21);
            ctx.fillText(guide.angle+"°",px,py);
        }
        const marker=Celestial.relationArcPoint(value.separation_deg,width,height);
        ctx.beginPath();ctx.arc(marker.x,marker.y,5,0,2*Math.PI);
        ctx.fillStyle=String(Colors.magenta);ctx.globalAlpha=1;
        ctx.shadowColor=String(Colors.magenta);
        ctx.shadowBlur=instrument.neonEnabled?12:0;
        ctx.fill();ctx.shadowBlur=0;
        ctx.strokeStyle=String(Colors.white);ctx.lineWidth=1;ctx.stroke();
        const centerX=width/2,centerY=Math.max(70,height*0.79);
        ctx.fillStyle=String(Colors.white);
        ctx.font="15px monospace";
        ctx.fillText(value.separation_deg.toFixed(2)+"°",
                     centerX-24,centerY-39);
        ctx.font="9px monospace";
        ctx.fillStyle=String(Colors.cyan);
        const aspectText=value.aspects.length
            ? value.aspects.join(" / ").toUpperCase()
            : "NO ASPECT IN ORB";
        ctx.fillText(aspectText.slice(0,27),
                     Celestial.clamp(centerX-aspectText.length*2.5,4,width-85),
                     centerY-21);
        // These dots label the two measured bodies, not their orbital locations.
        const first=Celestial.relationArcPoint(0,width,height);
        const second=Celestial.relationArcPoint(180,width,height);
        ctx.globalAlpha=1;
        for(let node of [
            {x:first.x,color:value.firstColor,label:value.first},
            {x:second.x,color:value.secondColor,label:value.second}
        ]){
            ctx.beginPath();ctx.arc(node.x,centerY,4,0,2*Math.PI);
            ctx.fillStyle=node.color;
            ctx.shadowColor=node.color;
            ctx.shadowBlur=instrument.neonEnabled?8:0;
            ctx.fill();ctx.shadowBlur=0;
            ctx.font="10px monospace";
            ctx.fillText(node.label.slice(0,12),
                Celestial.clamp(node.x-node.label.length*3,2,width-80),
                Celestial.clamp(centerY+18,13,height-6));
        }
        ctx.restore();
    }
    function paintChart(ctx) {
        const width=graphCanvas.width,height=graphCanvas.height;
        const view=instrument.viewWindow;
        const range=Celestial.rangeFor(instrument.graphModel,view,
                                       instrument.mode);
        const layout=Celestial.chartLayout(width,height);
        const series=instrument.mode==="aspects"
            ? instrument.graphModel.relationships
            : instrument.graphModel.series;
        const legend=Celestial.legendRows(instrument.graphModel,instrument.mode);
        ctx.save();
        ctx.font="10px monospace";
        ctx.lineWidth=1;
        ctx.globalAlpha=0.9;
        ctx.fillStyle=String(Colors.white);
        ctx.fillText(instrument.mode==="aspects"
                     ? "ECLIPTIC SEPARATION (°)" : "UNWRAPPED LONGITUDE (°)",
                     2,10);
        // Legend colors are the same as the rendered series colors.
        let legendX=layout.left;
        for(let l=0;l<legend.length;l++) {
            const label=legend[l];
            const labelWidth=Math.min(125,label.text.length*6+18);
            if(legendX+labelWidth>width-3)break;
            ctx.globalAlpha=1;
            ctx.fillStyle=label.color;
            ctx.fillRect(legendX,16,9,3);
            ctx.font="9px monospace";
            ctx.fillText(label.text,legendX+13,23);
            legendX+=labelWidth+5;
        }
        ctx.font="10px monospace";
        // Reserve a left gutter for ° ticks, plus bottom UTC date labels.
        for(let tick=0;tick<=4;tick++){
            const y=layout.top+tick*layout.height/4;
            ctx.globalAlpha=0.24;
            ctx.strokeStyle=String(Colors.cyan);
            ctx.beginPath();
            ctx.moveTo(layout.left,y);ctx.lineTo(layout.right,y);
            ctx.stroke();
            ctx.globalAlpha=0.82;
            ctx.fillStyle=String(Colors.white);
            ctx.fillText((range.max-(range.max-range.min)*tick/4)
                         .toFixed(1)+"°",2,y+3);
        }
        const timeTicks=[view.from,Math.round((view.from+view.to)/2),view.to];
        for(let ti=0;ti<timeTicks.length;ti++){
            const idx=timeTicks[ti];
            if(ti>0 && idx===timeTicks[ti-1])continue;
            const t=instrument.graphModel.times[idx];
            const x=Celestial.plotX(idx,view,layout);
            const text=Celestial.axisText(t).slice(5,16);
            ctx.globalAlpha=0.3;
            ctx.strokeStyle=String(Colors.cyan);
            ctx.beginPath();
            ctx.moveTo(x,layout.top);ctx.lineTo(x,layout.bottom);
            ctx.stroke();
            ctx.globalAlpha=0.85;
            ctx.fillStyle=String(Colors.white);
            const offset=ti===0?0:ti===2?text.length*6:text.length*3;
            ctx.fillText(text,x-offset,height-5);
        }
        for(let rowIndex=0;rowIndex<series.length;rowIndex++){
            const row=series[rowIndex];
            const points=instrument.mode==="aspects"?row.samples:row.rows;
            const isFocused=instrument.mode==="aspects" ||
                instrument.focusBody===row.body;
            ctx.strokeStyle=instrument.chartInk(rowIndex);
            ctx.globalAlpha=isFocused?1:0.65;
            ctx.lineWidth=isFocused?2.2:1.5;
            ctx.beginPath();
            for(let index=view.from;index<=view.to;index++){
                const value=instrument.mode==="aspects"
                    ? points[index].longitude_separation_deg
                    : points[index].unwrapped_longitude_deg;
                const x=Celestial.plotX(index,view,layout);
                const y=Celestial.plotY(value,range,layout);
                if(index===view.from)ctx.moveTo(x,y);
                else ctx.lineTo(x,y);
            }
            instrument.neonStroke(ctx,instrument.chartInk(rowIndex),
                                  isFocused?2.2:1.5,7);
        }
        const start=instrument.graphModel.times[view.from];
        const end=instrument.graphModel.times[view.to];
        if(instrument.graphModel.events.length>0){
            for(let e=0;e<instrument.graphModel.events.length;e++){
                const event=instrument.graphModel.events[e];
                const t=Date.parse(event.time_utc);
                if(t<start||t>end)continue;
                const x=layout.left+(t-start)/Math.max(1,end-start)*layout.width;
                const selected=instrument.chosenEvent &&
                    event.time_utc===instrument.chosenEvent.time_utc &&
                    event.name===instrument.chosenEvent.name;
                ctx.strokeStyle=selected?String(Colors.magenta):String(Colors.yellow);
                ctx.globalAlpha=selected?1:0.38;
                ctx.lineWidth=selected?2:1;
                ctx.beginPath();ctx.moveTo(x,layout.top);
                ctx.lineTo(x,layout.bottom);
                instrument.neonStroke(ctx,selected?Colors.magenta:Colors.yellow,
                                      selected?2:1,selected?9:5);
            }
        }
        const focusTime=instrument.graphModel.times[instrument.focusIndex];
        if(focusTime>=start && focusTime<=end){
            const focusX=layout.left+(focusTime-start)
                          /Math.max(1,end-start)*layout.width;
            ctx.strokeStyle=String(Colors.magenta);
            ctx.globalAlpha=0.95;
            ctx.lineWidth=1;
            ctx.beginPath();ctx.moveTo(focusX,layout.top);
            ctx.lineTo(focusX,layout.bottom);
            instrument.neonStroke(ctx,Colors.magenta,1,7);
            for(let rowIndex=0;rowIndex<series.length;rowIndex++){
                const row=series[rowIndex];
                const sample=instrument.mode==="aspects"
                    ? row.samples[instrument.focusIndex]
                    : row.rows[instrument.focusIndex];
                const value=instrument.mode==="aspects"
                    ? sample.longitude_separation_deg
                    : sample.unwrapped_longitude_deg;
                const y=Celestial.plotY(value,range,layout);
                ctx.beginPath();ctx.arc(focusX,y,3.5,0,2*Math.PI);
                ctx.fillStyle=instrument.chartInk(rowIndex);
                ctx.globalAlpha=1;
                ctx.shadowColor=instrument.chartInk(rowIndex);
                ctx.shadowBlur=instrument.neonEnabled?8:0;
                ctx.fill();ctx.shadowBlur=0;
            }
        }
        ctx.restore();
    }

    // M6b // A plotted cell is an actual sampled pair closest to a
    // conventional aspect-reference angle within its UTC bucket.
    function paintAspectMatrix(ctx) {
        const w=graphCanvas.width,h=graphCanvas.height;
        const data=instrument.aspectMatrix;
        ctx.save();
        ctx.font="9px monospace";
        ctx.textAlign="left";
        ctx.fillStyle=String(Colors.yellow);
        ctx.fillText("SOURCE PAIR // UTC × ANGLE",3,11,Math.max(20,w-145));
        if(!data.ready) {
            ctx.fillStyle=String(Colors.orange);
            ctx.fillText(data.reason,4,h/2,Math.max(20,w-8));
            ctx.restore();return;
        }
        const g=Matrix.geometry(w,h);
        if(!g){ctx.restore();return;}
        ctx.fillStyle=String(Colors.cyan);
        ctx.fillText(data.pair.map(Celestial.shortBodyName).join(" / ") +
                     " // ORB "+data.orb+"°",3,23,Math.max(20,w-8));
        for(let rowIndex=0;rowIndex<data.rows.length;rowIndex++){
            const row=data.rows[rowIndex];
            const center=g.top+(rowIndex+0.5)*g.cellHeight;
            ctx.font="9px monospace";
            ctx.textAlign="left";
            ctx.fillStyle=String(rowIndex===instrument.inspectedAspectRow
                ? Colors.yellow : Colors.white);
            ctx.globalAlpha=1;
            ctx.fillText(row.name,2,center+3,Math.max(20,g.left-6));
            for(let col=0;col<row.cells.length;col++){
                const cell=row.cells[col];
                const rect=Matrix.cellRect(g,col,rowIndex,
                                           data.columns.length);
                if(!rect)continue;
                ctx.globalAlpha=rowIndex%2===0?0.96:0.84;
                ctx.fillStyle=String(Colors.dark);
                ctx.fillRect(rect.x+0.5,rect.y+0.5,
                             Math.max(1,rect.width-1),
                             Math.max(1,rect.height-1));
                if(cell.inOrb){
                    ctx.fillStyle=String(cell.sampleIndex===instrument.focusIndex
                        ? Colors.yellow:Colors.magenta);
                    ctx.globalAlpha=cell.sampleIndex===instrument.focusIndex
                        ? 0.94:0.18+0.72*cell.strength;
                    ctx.fillRect(rect.x+1,rect.y+1,
                                 Math.max(1,rect.width-2),
                                 Math.max(1,rect.height-2));
                }
                if(cell.sampleIndex===instrument.focusIndex){
                    ctx.globalAlpha=0.95;
                    ctx.strokeStyle=String(Colors.yellow);
                    ctx.lineWidth=1;
                    ctx.strokeRect(rect.x+0.6,rect.y+0.6,
                                   Math.max(1,rect.width-1.2),
                                   Math.max(1,rect.height-1.2));
                }
            }
        }
        ctx.globalAlpha=0.8;
        ctx.strokeStyle=String(Colors.cyan);
        ctx.lineWidth=0.8;
        const cursorX=g.left+g.width*
            (instrument.focusIndex-data.from+0.5)/
            (data.to-data.from+1);
        ctx.beginPath();ctx.moveTo(cursorX,g.top);
        ctx.lineTo(cursorX,g.bottom);ctx.stroke();
        ctx.globalAlpha=1;
        ctx.fillStyle=String(Colors.white);
        ctx.font="9px monospace";
        ctx.textAlign="center";
        for(let i=0;i<3;i++){
            const time=[data.startMs,
                Math.round((data.startMs+data.endMs)/2),data.endMs][i];
            ctx.fillText(Celestial.axisText(time).slice(5,16),
                         g.left+g.width*i/2,g.bottom+11,
                         Math.max(20,g.width/3-8));
        }
        ctx.textAlign="left";
        ctx.fillStyle=String(Colors.orange);
        const chosen=data.rows[instrument.inspectedAspectRow] || data.rows[0];
        const current=instrument.graphModel.relationships[0]
                           .samples[instrument.focusIndex];
        const delta=Math.abs(current.longitude_separation_deg-chosen.angle_deg);
        ctx.fillText(chosen.name+" // GAP "+current.longitude_separation_deg.toFixed(2)
                     +"°  Δ "+delta.toFixed(2)+"° // SOURCE SAMPLE",
                     3,h-13,Math.max(20,w-6));
        ctx.fillText("BUCKET CLOSEST MEASURED SAMPLE // NO INTERPOLATION",
                     3,h-3,Math.max(20,w-6));
        ctx.restore();
    }

    // M6a // Sampled geocentric APPARENT longitude speed, ° per day.
    // Orange brackets denote uncertain sign-transition windows, not exact
    // astronomical station times. All values come from validated M4 rows.
    function paintRetrograde(ctx) {
        const w=graphCanvas.width,h=graphCanvas.height;
        const data=Retrograde.build(instrument.graphModel,
                                    instrument.viewWindow,instrument.focusIndex);
        ctx.save();
        ctx.font="9px monospace";
        ctx.fillStyle=String(Colors.yellow);
        ctx.textAlign="left";
        ctx.fillText("APPARENT LONGITUDE RATE // °/DAY",4,11,Math.max(20,w-8));
        if(!data.ready) {
            ctx.fillStyle=String(Colors.orange);
            ctx.fillText(data.reason,4,h/2,Math.max(20,w-8));
            ctx.restore();return;
        }
        const g=Retrograde.layout(w,h,data.lanes.length);
        if(!g){ctx.restore();return;}
        ctx.fillStyle=String(Colors.cyan);
        ctx.fillText("DIRECT",4,24);
        ctx.fillStyle=String(Colors.magenta);
        ctx.fillText("RETRO",54,24);
        ctx.fillStyle=String(Colors.orange);
        ctx.fillText("ORANGE // STATION WINDOW",102,24,Math.max(25,w-105));
        ctx.beginPath();
        ctx.rect(g.left,g.top,g.width,g.height);
        ctx.clip();
        for(let j=0;j<data.lanes.length;j++) {
            const lane=data.lanes[j];
            const mid=g.top+(j+0.5)*g.laneHeight;
            if(j%2===0){
                ctx.globalAlpha=0.4;
                ctx.fillStyle=String(Colors.dark);
                ctx.fillRect(g.left,g.top+j*g.laneHeight,g.width,g.laneHeight);
            }
            ctx.globalAlpha=0.5;
            ctx.strokeStyle=String(Colors.cyan);
            ctx.lineWidth=0.8;
            ctx.beginPath();ctx.moveTo(g.left,mid);ctx.lineTo(g.right,mid);
            ctx.stroke();
            for(let k=0;k<lane.points.length;k++){
                const sample=lane.points[k];
                const p=Retrograde.samplePoint(sample,lane,g,j);
                if(!p)continue;
                ctx.strokeStyle=String(sample.motion==="retrograde"
                    ? Colors.magenta : sample.motion==="direct"
                    ? Colors.cyan : Colors.yellow);
                ctx.lineWidth=sample.index===instrument.focusIndex?2.3:1.5;
                ctx.globalAlpha=sample.index===instrument.focusIndex?1:0.72;
                ctx.beginPath();ctx.moveTo(p.x,p.cy);ctx.lineTo(p.x,p.y);
                ctx.stroke();
            }
        }
        for(let i=0;i<data.boundaries.length;i++){
            const b=data.boundaries[i];
            const laneIndex=data.lanes.findIndex(x=>x.body===b.body);
            if(laneIndex<0)continue;
            const x1=g.left+g.width*b.fromFraction;
            const x2=g.left+g.width*b.toFraction;
            const y=g.top+laneIndex*g.laneHeight+4;
            ctx.globalAlpha=0.95;
            ctx.strokeStyle=String(Colors.orange);
            ctx.lineWidth=1;
            ctx.beginPath();
            ctx.moveTo(x1,y+4);ctx.lineTo(x1,y);
            ctx.lineTo(x2,y);ctx.lineTo(x2,y+4);ctx.stroke();
        }
        const cursor=Retrograde.fraction(data.focusMs,data.startMs,data.endMs);
        ctx.globalAlpha=0.85;
        ctx.strokeStyle=String(Colors.yellow);
        ctx.lineWidth=1;
        ctx.beginPath();
        ctx.moveTo(g.left+g.width*cursor,g.top);
        ctx.lineTo(g.left+g.width*cursor,g.bottom);
        ctx.stroke();
        ctx.restore();
        ctx.save();
        ctx.font="9px monospace";
        for(let j=0;j<data.lanes.length;j++){
            const lane=data.lanes[j],cy=g.top+(j+0.5)*g.laneHeight;
            ctx.fillStyle=String(Colors.white);
            ctx.textAlign="left";
            ctx.fillText(Celestial.shortBodyName(lane.body),2,cy+3,
                         Math.max(10,g.left-5));
            ctx.fillStyle=String(lane.focusMotion==="retrograde"
                ? Colors.magenta : lane.focusMotion==="direct"
                ? Colors.cyan : Colors.yellow);
            ctx.textAlign="right";
            ctx.fillText(lane.focusRate.toFixed(3)+"°/D",
                         g.right-3,cy-g.laneHeight*0.3,
                         Math.max(25,g.width*0.28));
        }
        ctx.fillStyle=String(Colors.white);
        ctx.textAlign="center";
        for(let i=0;i<3;i++){
            const t=[data.startMs,
                     Math.round((data.startMs+data.endMs)/2),
                     data.endMs][i];
            ctx.fillText(Celestial.axisText(t).slice(5,16),
                         g.left+g.width*i/2,g.bottom+11,
                         Math.max(20,g.width/3-8));
        }
        ctx.fillStyle=String(Colors.orange);
        ctx.textAlign="left";
        ctx.fillText("SAMPLED JPL RATES // EXACT STATION UTC UNKNOWN",
                     3,h-4,Math.max(20,w-6));
        ctx.restore();
    }

    Column {
        anchors.fill: parent
        anchors.margins: instrument.compactMode ? 0 : 10
        spacing: instrument.compactMode ? 2 : 5

        Row {
            width: parent.width
            visible: !instrument.compactMode
            height: instrument.compactMode ? 0 : 27
            spacing: 8
            GohuText {
                width: Math.max(0,parent.width-225)
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                font.pixelSize: 13
                color: Colors.magenta
                text: "MAGICK // CELESTIAL INSTRUMENT"
                elide: Text.ElideRight
            }
            QuietText {
                width: 217
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                horizontalAlignment: Text.AlignRight
                font.pixelSize: 9
                color: instrument.graphModel.ready
                       ? Colors.cyan:Colors.orange
                elide: Text.ElideRight
                text: instrument.graphModel.ready
                    ? instrument.graphModel.source+" // "
                      +instrument.graphModel.hash
                    : "NO CALCULATION SOURCE"
            }
        }

        Row {
            id: modeRow
            width: parent.width
            height: instrument.compactMode ? 18 : 27
            spacing: instrument.compactMode ? 2 : 5
            Repeater {
                model: instrument.compactMode ? [
                    {id:"wheel",label:"ZODIAC"},
                    {id:"motion",label:"MOTION"},
                    {id:"retro",label:"RETRO"},
                    {id:"aspects",label:"ASPECTS"},
                    {id:"relations",label:"RELATIONS"},
                    {id:"network",label:"NETWORK"},
                    {id:"helio",label:"HELIO"}
                ] : [
                    {id:"wheel",label:"ZODIAC"},
                    {id:"motion",label:"MOTION"},
                    {id:"retro",label:"RETRO"},
                    {id:"aspects",label:"ASPECTS"},
                    {id:"relations",label:"RELATIONS"},
                    {id:"network",label:"NETWORK"}
                ]
                delegate: ActionButton {
                    required property var modelData
                    width: Math.max(1,(modeRow.width-modeRow.spacing*
                        (instrument.compactMode ? 6 : 5))/
                        (instrument.compactMode ? 7 : 6))
                    height: modeRow.height
                    contentPadding: instrument.compactMode ? 1 : 3
                    label: modelData.label
                    labelPixelSize: instrument.compactMode ? 8 : 10
                    selected: instrument.mode === modelData.id
                    accentColor: selected ? Colors.magenta : Colors.cyan
                    onClicked: instrument.mode = modelData.id
                }
            }
        }

        Rectangle {
            id: chartFrame
            width: parent.width
            height: instrument.compactMode
                    ? Math.max(1,instrument.height-20)
                    : Math.max(150,instrument.height-254)
            color: Colors.dark
            border.width: 1
            border.color: Colors.cyan
            clip: true

            Canvas {
                id: graphCanvas
                visible: instrument.mode !== "network"
                         && instrument.mode !== "helio"
                anchors.fill: parent
                anchors.margins: instrument.compactMode ? 3 : 17
                onPaint: {
                    const ctx=getContext("2d");
                    ctx.clearRect(0,0,width,height);
                    if(!instrument.graphModel.ready)return;
                    if(instrument.mode==="wheel") {
                        if(instrument.zodiacPresentation==="compare")
                            instrument.paintEpochCompare(ctx);
                        else instrument.paintWheel(ctx);
                    }
                    else if(instrument.mode==="relations")instrument.paintRelations(ctx);
                    else if(instrument.mode==="retro")instrument.paintRetrograde(ctx);
                    else if(instrument.mode==="aspects"
                            && instrument.aspectPresentation==="matrix")
                        instrument.paintAspectMatrix(ctx);
                    else instrument.paintChart(ctx);
                }
            }

            // M6b // Second-level ASPECTS selection, not an eighth main tab.
            Row {
                id: aspectViewControls
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.topMargin: 3
                anchors.rightMargin: 4
                spacing: 3
                visible: instrument.mode==="aspects"
                z: 4
                Repeater {
                    model: [
                        {id:"curve",label:"CURVE"},
                        {id:"matrix",label:"MATRIX"}
                    ]
                    delegate: ActionButton {
                        required property var modelData
                        width: 58
                        height: 20
                        label: modelData.label
                        labelPixelSize: 8
                        contentPadding: 1
                        selected: instrument.aspectPresentation===modelData.id
                        accentColor: selected ? Colors.magenta : Colors.cyan
                        onClicked: instrument.aspectPresentation=modelData.id
                    }
                }
            }

            MouseArea {
                id: pointer
                anchors.fill: graphCanvas
                enabled: instrument.graphModel.ready
                         && instrument.mode !== "network"
                         && instrument.mode !== "helio"
                hoverEnabled: true
                preventStealing: true
                acceptedButtons: Qt.LeftButton
                cursorShape: Qt.CrossCursor
                property real previousX: 0
                property real gestureOriginX: 0
                property int gestureStartIndex: -1
                property bool panning: false
                function sampleFraction(x) {
                    return instrument.mode==="wheel" || instrument.mode==="relations"
                        ? x/Math.max(1,width)
                        : Celestial.plotFraction(x,width,height);
                }

                onPressed: function(mouse) {
                    previousX=mouse.x;
                    gestureOriginX=mouse.x;
                    panning=false;
                    // A wheel drag must start at the CURRENT sample, not
                    // jump to the timestamp mapped to the canvas's X value.
                    // Idle hovering over a small wheel must not scrub time.
                    if(instrument.mode==="wheel" ||
                       instrument.mode==="relations")
                        instrument.hoveredIndex=-1;
                    gestureStartIndex=instrument.focusIndex;
                }
                onPositionChanged: function(mouse) {
                    if (!instrument.graphModel.ready)return;
                    if (pressed) {
                        if (Math.abs(mouse.x-gestureOriginX)>5)panning=true;
                        if (panning && instrument.mode!=="wheel" &&
                            instrument.mode!=="relations" && instrument.zoom>1) {
                            instrument.panPosition=Celestial.clamp(
                                instrument.panPosition
                                -(mouse.x-previousX)
                                /Math.max(1,Celestial.chartLayout(width,height).width),
                                0,1);
                        } else if (panning && (instrument.mode==="wheel" ||
                                                 instrument.mode==="relations")) {
                            const next=Celestial.wheelDragIndex(
                                instrument.graphModel,instrument.viewWindow,
                                gestureStartIndex,mouse.x-gestureOriginX);
                            // Only update state when a source sample changes.
                            // Continuous unnecessary repaints cause lag on
                            // glowing Qt Canvas artwork during pointer moves.
                            if(next>=0 && next!==instrument.lockedIndex){
                                instrument.eventOrdinal=-1;
                                instrument.lockedIndex=next;
                            }
                        }
                        previousX=mouse.x;
                    } else if (instrument.lockedIndex<0 &&
                               instrument.mode!=="wheel" &&
                               instrument.mode!=="relations") {
                        let next=-1;
                        if(instrument.mode==="aspects" &&
                           instrument.aspectPresentation==="matrix"){
                            const cell=Matrix.pick(instrument.aspectMatrix,
                                Matrix.geometry(width,height),mouse.x,mouse.y);
                            next=cell?cell.sampleIndex:-1;
                        } else {
                            next=Celestial.indexAtFraction(
                                instrument.graphModel,instrument.viewWindow,
                                sampleFraction(mouse.x));
                        }
                        if(next>=0)
                            if(next!==instrument.hoveredIndex)
                                instrument.hoveredIndex=next;
                    }
                }
                onClicked: function(mouse) {
                    if(panning || !instrument.graphModel.ready)return;
                    if(instrument.mode==="wheel"){
                        let body=null;
                        if(instrument.zodiacPresentation==="compare") {
                            const match=Epoch.pick(instrument.epochComparison,
                                Epoch.geometry(width,height),mouse.x,mouse.y);
                            body=match?match.body:null;
                        }else{
                            const radius=Math.max(30,Math.min(graphCanvas.width,
                                                graphCanvas.height)*0.36);
                            const nx=0.5+(mouse.x-graphCanvas.width/2)*0.36/radius;
                            const ny=0.5+(mouse.y-graphCanvas.height/2)*0.36/radius;
                            body=Celestial.nearestWheelBody(
                                instrument.graphModel,instrument.focusIndex,nx,ny);
                        }
                        if(body===null)return;
                        instrument.selectedBody=body;
                        instrument.eventOrdinal=-1;
                        instrument.lockedIndex=instrument.focusIndex;
                    } else if(instrument.mode==="relations"){
                        const pair=Celestial.relationAt(instrument.graphModel,
                                                        instrument.focusIndex);
                        if(!pair)return;
                        instrument.selectedBody=pair.bodies[mouse.x<width/2?0:1];
                        instrument.eventOrdinal=-1;
                        instrument.lockedIndex=instrument.focusIndex;
                    } else if(instrument.mode==="aspects" &&
                              instrument.aspectPresentation==="matrix"){
                        const cell=Matrix.pick(instrument.aspectMatrix,
                            Matrix.geometry(width,height),mouse.x,mouse.y);
                        if(!cell)return;
                        instrument.eventOrdinal=-1;
                        instrument.inspectedAspectRow=cell.row;
                        instrument.lockedIndex=cell.sampleIndex;
                    } else {
                        instrument.eventOrdinal=-1;
                        instrument.lockedIndex=Celestial.indexAtFraction(
                            instrument.graphModel,instrument.viewWindow,
                            sampleFraction(mouse.x));
                    }
                }
                onExited: {
                    if(!pressed && instrument.lockedIndex<0)
                        instrument.hoveredIndex=-1;
                }
                onWheel: function(wheel) {
                    if(!instrument.graphModel.ready)return;
                    instrument.zoom=Celestial.clamp(
                        instrument.zoom*(wheel.angleDelta.y>0?1.4:1/1.4),
                        1,8);
                    wheel.accepted=true;
                }
            }

            // M6c // WHEEL/COMPARE are alternate views of the existing
            // JPL zodiac instrument, never a new top-level menu tab.
            Row {
                id: compareControls
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.topMargin: 3
                anchors.rightMargin: 4
                spacing: 3
                visible: instrument.mode==="wheel"
                z: 4
                Repeater {
                    model: [
                        {id:"wheel",label:"WHEEL"},
                        {id:"compare",label:"COMPARE"},
                        {id:"pin",label:"PIN REF"}
                    ]
                    delegate: ActionButton {
                        required property var modelData
                        width: modelData.id==="pin"?64:58
                        height: 20
                        contentPadding: 1
                        label: modelData.label
                        labelPixelSize: 8
                        selected: modelData.id!=="pin" &&
                                  instrument.zodiacPresentation===modelData.id
                        accentColor: modelData.id==="pin" ?
                            Colors.yellow : selected ? Colors.magenta : Colors.cyan
                        available: modelData.id!=="pin" || instrument.graphModel.ready
                        onClicked: {
                            if(modelData.id==="pin"){
                                if(instrument.graphModel.ready &&
                                   instrument.focusIndex>=0) {
                                    instrument.referenceIndex=instrument.focusIndex;
                                    instrument.zodiacPresentation="compare";
                                }
                            }else instrument.zodiacPresentation=modelData.id;
                        }
                    }
                }
            }

            // V4a read-only consumer of THIS SAME validated M4 JPL model
            // and sample index. No source lifecycle, request or new ephemeris.
            StationCosmosCelestialNetwork {
                id: v4aNetwork
                anchors.fill: parent
                anchors.margins: instrument.compactMode ? 3 : 17
                visible: instrument.mode === "network"
                         || (instrument.compactMode && instrument.mode === "helio")
                compactMode: instrument.compactMode
                showCompactHelioControls: instrument.showCompactHelioControls
                displayMode: instrument.compactMode && instrument.mode === "helio"
                             ? "heliocentric" : instrument.networkMode
                onCompactNetworkModeRequested: function(mode) {
                    if(instrument.compactMode &&
                       (mode==="chords" || mode==="depth"))
                        instrument.networkMode=mode;
                }
                graphModel: instrument.graphModel
                // Existing single M4 on-demand result, not a second provider.
                spatialPayload: instrument.visualData
                focusIndex: instrument.focusIndex
                selectedBody: instrument.selectedBody
                neonEnabled: instrument.neonEnabled
                onBodyPicked: function(body) {
                    instrument.selectedBody=body;
                    instrument.eventOrdinal=-1;
                    instrument.lockedIndex=instrument.focusIndex;
                }
                onSampleScrubbed: function(originIndex,offsetPixels) {
                    const next=Celestial.wheelDragIndex(
                        instrument.graphModel,instrument.viewWindow,
                        originIndex,offsetPixels);
                    if(next>=0 && next!==instrument.lockedIndex) {
                        instrument.eventOrdinal=-1;
                        instrument.lockedIndex=next;
                    }
                }
                onZoomRequested: function(direction) {
                    instrument.zoom=Celestial.clamp(
                        instrument.zoom*(direction>0?1.4:1/1.4),1,8);
                }
            }

            GohuText {
                anchors.centerIn: parent
                width: Math.max(0,parent.width-32)
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                font.pixelSize: instrument.compactMode ? 9 : 12
                color: Colors.orange
                visible: !instrument.graphModel.ready
                text: instrument.graphModel.reason
            }

            QuietText {
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.margins: 4
                font.pixelSize: 9
                color: Colors.cyan
                text: instrument.mode==="network"
                    ? "NETWORK // CHORDS ARE LONGITUDE GAPS // NOT ORBITS"
                    : instrument.mode==="wheel" || instrument.mode==="relations"
                    ? "DRAG // TIME   |   CLICK // BODY   |   SCROLL // ZOOM TIME"
                    : "DRAG // PAN TIME   |   CLICK // LOCK   |   SCROLL // ZOOM"
                visible: instrument.graphModel.ready
                         && !instrument.compactMode
            }
        }

        // M5g // Clickable timeline is derived exclusively from M4 events.
        // A click outside an event selects the nearest existing M4 sample.
        Rectangle {
            id: eventTimeline
            visible: !instrument.compactMode
            width: parent.width
            height: instrument.compactMode ? 0 : 30
            color: Colors.dark
            border.width: 1
            border.color: Colors.blue
            clip: false
            Canvas {
                id: eventTimelineCanvas
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                onPaint: {
                    const ctx=getContext("2d");
                    ctx.clearRect(0,0,width,height);
                    if(!instrument.graphModel.ready)return;
                    const markers=Celestial.timelineMarkers(
                        instrument.graphModel,instrument.viewWindow);
                    ctx.strokeStyle=String(Colors.cyan);
                    ctx.globalAlpha=0.75;
                    ctx.lineWidth=2;
                    ctx.shadowColor=String(Colors.cyan);
                    ctx.shadowBlur=instrument.neonEnabled?9:0;
                    ctx.beginPath();
                    ctx.moveTo(0,height/2);ctx.lineTo(width,height/2);
                    ctx.stroke();
                    ctx.shadowBlur=0;
                    const kindColors={
                        "crossing":String(Colors.yellow),
                        "station":String(Colors.magenta),
                        "candidate":String(Colors.orange)
                    };
                    for(let marker of markers){
                        const px=marker.fraction*width;
                        const selected=marker.ordinal===instrument.eventOrdinal;
                        ctx.strokeStyle=kindColors[marker.kind];
                        ctx.globalAlpha=selected?1:0.8;
                        ctx.lineWidth=selected?3:2;
                        ctx.shadowColor=kindColors[marker.kind];
                        ctx.shadowBlur=instrument.neonEnabled?8:0;
                        ctx.beginPath();
                        ctx.moveTo(px,selected?1:5);
                        ctx.lineTo(px,height-5);
                        ctx.stroke();
                        ctx.shadowBlur=0;
                    }
                    const t=instrument.graphModel.times[instrument.focusIndex];
                    const v=instrument.viewWindow;
                    const start=instrument.graphModel.times[v.from];
                    const end=instrument.graphModel.times[v.to];
                    if(t>=start && t<=end){
                        const px=(t-start)/Math.max(1,end-start)*width;
                        ctx.globalAlpha=1;
                        ctx.fillStyle=String(Colors.white);
                        ctx.shadowColor=String(Colors.white);
                        ctx.shadowBlur=instrument.neonEnabled?7:0;
                        ctx.beginPath();ctx.arc(px,height/2,2.5,0,Math.PI*2);
                        ctx.fill();ctx.shadowBlur=0;
                    }
                }
            }
            // M5h // Slider-style grab handle. It follows a real M4
            // sample timestamp and never invents intermediate ephemeris data.
            Rectangle {
                id: timelineThumb
                z: 2
                visible: instrument.graphModel.ready
                         && instrument.timelineThumbFraction !== null
                width: 17
                height: 20
                radius: 3
                x: eventTimelineCanvas.x
                   + (instrument.timelineThumbFraction === null ? 0
                      : instrument.timelineThumbFraction*eventTimelineCanvas.width)
                   - width/2
                anchors.verticalCenter: parent.verticalCenter
                color: timelineInput.pressed ? Colors.yellow : Colors.white
                border.width: 1
                border.color: Colors.magenta

                RectangularShadow {
                    anchors.fill: parent
                    z: -1
                    spread: 5
                    opacity: instrument.neonEnabled ? 0.75 : 0.0
                    color: timelineInput.pressed ? Colors.orange : Colors.magenta
                }
                Row {
                    anchors.centerIn: parent
                    spacing: 3
                    Repeater {
                        model: 2
                        Rectangle {
                            width: 2
                            height: 9
                            radius: 1
                            color: Colors.magenta
                        }
                    }
                }
                Behavior on x {
                    enabled: !timelineInput.pressed
                    NumberAnimation { duration: 80; easing.type: Easing.OutQuad }
                }
            }
            MouseArea {
                id: timelineInput
                z: 3
                anchors.fill: eventTimelineCanvas
                enabled: instrument.graphModel.ready
                hoverEnabled: true
                preventStealing: true
                cursorShape: Qt.SizeHorCursor
                acceptedButtons: Qt.LeftButton

                property real pressX: 0
                property real grabOffset: 0
                property bool didDrag: false

                function scrubTo(x) {
                    const index=Celestial.timelineSampleIndex(
                        instrument.graphModel,instrument.viewWindow,x,width);
                    if(index < 0)return;
                    instrument.eventOrdinal=-1;
                    instrument.lockedIndex=index;
                }
                onPressed: function(mouse) {
                    pressX=mouse.x;
                    didDrag=false;
                    const centerX=Celestial.timelineHandleX(
                        instrument.graphModel,instrument.viewWindow,
                        instrument.focusIndex,width);
                    grabOffset=centerX!==null && Math.abs(mouse.x-centerX)<=13
                        ? mouse.x-centerX : 0;
                }
                onPositionChanged: function(mouse) {
                    if(!pressed)return;
                    if(Math.abs(mouse.x-pressX)>3)didDrag=true;
                    if(didDrag)scrubTo(mouse.x-grabOffset);
                }
                onReleased: function(mouse) {
                    if(!didDrag){
                        // Preserve the existing clickable M4 event markers.
                        const chosen=Celestial.timelinePick(instrument.graphModel,
                            instrument.viewWindow,mouse.x,width,10);
                        if(chosen){
                            instrument.eventOrdinal=chosen.ordinal;
                            instrument.lockedIndex=chosen.sampleIndex;
                        }else{
                            scrubTo(mouse.x);
                        }
                    }
                    didDrag=false;
                    grabOffset=0;
                }
                onCanceled: {
                    didDrag=false;
                    grabOffset=0;
                }
            }
        }

        // Event times are backend-calculated; the wheel/curve is deliberately
        // locked to the nearest *sample*, not an invented interpolated point.
        Row {
            visible: !instrument.compactMode
            width: parent.width
            height: instrument.compactMode ? 0 : 24
            spacing: 5
            ActionButton {
                width: 79
                height: 24
                label: "◀ EVENT"
                labelPixelSize: 9
                contentPadding: 2
                accentColor: Colors.yellow
                available: instrument.graphModel.ready && instrument.eventsInView.length>0
                onClicked: instrument.stepToEvent(-1)
            }
            QuietText {
                width: Math.max(0,parent.width-158-10)
                height: 24
                font.pixelSize: 9
                verticalAlignment: Text.AlignVCenter
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                color: Colors.white
                text: Celestial.eventLabel(instrument.graphModel,
                                          instrument.viewWindow,instrument.eventOrdinal)
            }
            ActionButton {
                width: 79
                height: 24
                label: "EVENT ▶"
                labelPixelSize: 9
                contentPadding: 2
                accentColor: Colors.yellow
                available: instrument.graphModel.ready && instrument.eventsInView.length>0
                onClicked: instrument.stepToEvent(1)
            }
        }

        Row {
            visible: !instrument.compactMode
            width: parent.width
            height: instrument.compactMode ? 0 : 30
            spacing: 5
            Repeater {
                model: [
                    {id:"back",label:"◀ TIME"},
                    {id:"next",label:"TIME ▶"},
                    {id:"unlock",label:"UNLOCK"},
                    {id:"reset",label:"RESET"}
                ]
                delegate: ResetButton {
                    resetArtworkEnabled:modelData.id==="reset"
                    required property var modelData
                    width: Math.max(1,(parent.width-15)/4)
                    height: 29
                    label: modelData.label
                    labelPixelSize: 10
                    contentPadding: 3
                    accentColor: modelData.id==="reset"
                                 ? Colors.orange:Colors.cyan
                    available: instrument.graphModel.ready
                    onClicked: {
                        if(modelData.id==="back") {
                            instrument.eventOrdinal=-1;
                            instrument.lockedIndex=Celestial.clamp(
                                instrument.focusIndex-1,0,
                                instrument.graphModel.sampleCount-1);
                        } else if(modelData.id==="next") {
                            instrument.eventOrdinal=-1;
                            instrument.lockedIndex=Celestial.clamp(
                                instrument.focusIndex+1,0,
                                instrument.graphModel.sampleCount-1);
                        } else if(modelData.id==="unlock") {
                            instrument.eventOrdinal=-1;
                            instrument.lockedIndex=-1;
                        }
                        else if(modelData.id==="reset"){
                            instrument.lockedIndex=-1;
                            instrument.hoveredIndex=-1;
                            instrument.zoom=1;
                            instrument.panPosition=0.5;
                            instrument.selectedBody="";
                            instrument.eventOrdinal=-1;
                        }
                    }
                }
            }
        }

        GohuText {
            visible: !instrument.compactMode
            width: parent.width
            height: instrument.compactMode ? 0 : 14
            font.pixelSize: 10
            color: Colors.white
            elide: Text.ElideRight
            text: instrument.graphModel.ready
                ? Celestial.axisText(
                    instrument.graphModel.times[instrument.focusIndex])
                    +" // "+Celestial.bodyDetails(instrument.graphModel,
                        instrument.focusIndex,instrument.focusBody)
                : "NO SOURCE-VERIFIED OBSERVATION OR CALCULATION"
        }
        QuietText {
            visible: !instrument.compactMode
            width: parent.width
            height: instrument.compactMode ? 0 : 14
            font.pixelSize: 10
            color: Colors.cyan
            elide: Text.ElideRight
            text: Celestial.pairDetails(instrument.graphModel,
                                        instrument.focusIndex)
        }
        QuietText {
            visible: !instrument.compactMode
            width: parent.width
            height: instrument.compactMode ? 0 : 14
            font.pixelSize: 9
            color: Colors.yellow
            elide: Text.ElideRight
            text: instrument.chosenEvent
                ? "CALCULATED EVENT TIME // PLANET POSITIONS USE NEAREST SAMPLE"
                : "GEOCENTRIC / TROPICAL REFERENCE // SAMPLED EVENTS NOT EXHAUSTIVE"
        }
    }
}
