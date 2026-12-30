import QtQuick
import "SoulFolderPolicy.js" as Folders
import "SoulTextPolicy.js" as TextPolicy
import "SoulStampBrushPolicy.js" as Stamp
import "SoulPixelBrushPolicy.js" as Pixel
import "SoulBrushDabPolicy.js" as Brush
// Paint actual ordered document layers. This is reused by the artboard and
// miniature; the owner supplies exact content and admitted local asset sources.
Item{
    id:root
    objectName:objectPrefix+"LayerContent"
    required property var board
    required property var layers
    required property real zoom
    property real offsetX:0
    property real offsetY:0
    property int sourceLimit:8192
    property string objectPrefix:"soulArtboard"
    property var pendingStroke:null
    property var pendingGradient:null
    clip:true
    property bool isolatedLayer:false
    // A document commit replaces layer records, not layer identity. Repeating
    // the entire object array destroyed every texture (including unchanged
    // image decoders) on a stroke release. Keep delegates keyed by board/layer
    // and reconcile only actual structure; never retain another board's pixels.
    property string layerScope:""
    property var anonymousBoard:null
    property int boardScopeRevision:0
    property bool layerModelReady:false
    property int layerStructureRevision:0
    ListModel{id:layerIds}
    function syncLayerIds(){
        if(!layerModelReady)return;
        const scope=board?.id??"";
        let changed=false;
        if(scope!==layerScope||!scope&&board!==anonymousBoard){layerIds.clear();layerScope=scope;anonymousBoard=scope?null:board;boardScopeRevision++;changed=true;}
        const ids=layers.map(l=>l.id);
        for(let i=layerIds.count-1;i>=0;i--)if(!ids.includes(layerIds.get(i).layerId)){layerIds.remove(i);changed=true;}
        for(let i=0;i<ids.length;i++){
            let j=i;while(j<layerIds.count&&layerIds.get(j).layerId!==ids[i])j++;
            if(j===layerIds.count){layerIds.insert(i,{layerId:ids[i]});changed=true;}
            else if(j!==i){layerIds.move(j,i,1);changed=true;}
        }
        if(changed)layerStructureRevision++;
    }
    Component.onCompleted:{layerModelReady=true;syncLayerIds();}
    onLayersChanged:syncLayerIds()
    onBoardChanged:syncLayerIds()
    readonly property var compositionBoard:isolatedLayer?null:board
    readonly property bool blending:layers.some(l=>(isolatedLayer?l.visible:Folders.visible(compositionBoard,l))&&l.opacity>0&&((l.blendMode??"normal")!=="normal"||!isolatedLayer&&!!l.folderId||!isolatedLayer&&!!l.clipBaseId))
    readonly property bool rawReady:{
        const revision=layerStructureRevision;
        if(!layerModelReady||layerRepeater.count!==layers.length)return false;
        for(let i=0;i<layerRepeater.count;i++){const item=layerRepeater.itemAt(i);if(!item||item.layerId!==layers[i].id||!item.renderReady)return false;}return true;
    }
    readonly property bool sampleReady:blending?blendLoader.item?.ready===true:rawReady
    readonly property var blendSources:{const revision=layerStructureRevision;const list=[];for(let i=0;i<layerRepeater.count;i++){const item=layerRepeater.itemAt(i),l=layers[i];if(item&&item.layerId===l?.id&&l.visible&&l.opacity>0&&(l.content.length>0||pendingStroke?.layerId===l.id||pendingGradient?.layerId===l.id))list.push({item:item,layer:isolatedLayer?Object.assign({},l,{folderId:""}):l});}return Folders.build(compositionBoard,list)??[];}
    readonly property string blendSignature:blending?JSON.stringify([width,height,zoom,offsetX,offsetY,board?.assetSources,compositionBoard?.layerFolders,layers.map(l=>[l.id,l.visible,l.opacity,l.blendMode??"normal",l.folderId,l.clipBaseId,l.content]),pendingStroke,pendingGradient]):""
    Loader{id:blendLoader;anchors.fill:parent;active:root.blending;z:2;sourceComponent:SoulLayerBlendCompositor{sources:root.blendSources;sourcesReady:root.rawReady;signature:root.blendSignature;objectPrefix:root.objectPrefix;sourceZoom:root.zoom;sourceOffsetX:root.offsetX;sourceOffsetY:root.offsetY;sourceScope:root.boardScopeRevision}}
    Repeater{
        id:layerRepeater
        model:layerIds
        onItemAdded:root.layerStructureRevision++
        onItemRemoved:root.layerStructureRevision++
        Item{
            id:layerHost
            required property string layerId
            required property int index
            readonly property var modelData:root.layers.find(l=>l.id===layerId)??{id:layerId,visible:false,opacity:0,content:[]}
            z:index
            objectName:root.objectPrefix+"Layer_"+modelData.id
            x:root.blending?-width-2:0;y:0;width:parent.width;height:parent.height
            visible:(root.isolatedLayer?modelData.visible:Folders.visible(root.compositionBoard,modelData))&&(!root.blending||modelData.opacity>0)
            opacity:root.blending?1:modelData.opacity/100
            // Keep decoded image mounts across ordinary vector/raster
            // edits. Only changed image record lists replace image delegates.
            property var imageMarks:[]
            property string imageSignature:""
            function syncImages(){
                const marks=modelData.content.filter(mark=>mark.kind==="image"),signature=JSON.stringify(marks);
                if(signature!==imageSignature){imageSignature=signature;imageMarks=marks;}
            }
            Component.onCompleted:syncImages()
            onModelDataChanged:syncImages()
            readonly property bool imagesReady:{if(images.count!==imageMarks.length)return false;for(let i=0;i<images.count;i++){const item=images.itemAt(i);if(!item||item.status!==Image.Ready)return false;}return true;}
            readonly property bool renderReady:!visible||opacity===0||imagesReady&&!imageSettled.running&&(!strokePaint.active||strokePaint.item?.paintReady===true)
            // Qt can announce asynchronous Image.Ready before the Canvas
            // drawImage image source is usable in the next scene-graph turn.
            // One component-owned settle repaint, only on a real decode.
            Timer{id:imageSettled;interval:16;onTriggered:strokePaint.item?.invalidatePaint()}
            onImagesReadyChanged:{strokePaint.item?.invalidatePaint();if(imagesReady&&imageMarks.length)imageSettled.restart();}
            Repeater{
                id:images
                model:layerHost.imageMarks
                Image{
                    required property var modelData
                    objectName:root.objectPrefix+"Image_"+modelData.sha256
                    source:layerHost.visible&&layerHost.opacity>0?(root.board?.assetSources?.[modelData.sha256]??""):""
                    asynchronous:true;cache:false;smooth:true
                    x:-root.offsetX;y:-root.offsetY
                    width:modelData.width*root.zoom;height:modelData.height*root.zoom
                    // Full source at 1:1; bounded mip-like source size below that.
                    readonly property real decodeScale:Math.min(1,root.sourceLimit/Math.max(modelData.width,modelData.height),Math.pow(2,Math.ceil(Math.log2(Math.max(root.zoom,1/128)))))
                    sourceSize.width:Math.max(1,Math.ceil(modelData.width*decodeScale));sourceSize.height:Math.max(1,Math.ceil(modelData.height*decodeScale))
                    fillMode:Image.Stretch;visible:false
                    onStatusChanged:{strokePaint.item?.invalidatePaint();if(status===Image.Ready)imageSettled.restart();}
                    onSourceChanged:strokePaint.item?.invalidatePaint()
                }
            }
            Loader{
                id:strokePaint
                anchors.fill:parent
                readonly property var marks:layerHost.modelData.content.filter(mark=>mark.kind==="stroke"||mark.kind==="region-fill"||mark.kind==="text"||mark.kind==="raster-patch"||mark.kind==="raster-cut"||mark.kind==="raster-keep")
                readonly property var pending:root.pendingStroke?.boardId===root.board?.id&&root.pendingStroke?.layerId===layerHost.modelData.id?root.pendingStroke.mark:null
                readonly property var gradient:root.pendingGradient?.boardId===root.board?.id&&root.pendingGradient?.layerId===layerHost.modelData.id&&Math.hypot(root.pendingGradient.end[0]-root.pendingGradient.start[0],root.pendingGradient.end[1]-root.pendingGradient.start[1])>=1?{kind:"region-fill",runs:root.pendingGradient.runs,paint:{kind:"gradient",colorA:root.pendingGradient.colorA,colorB:root.pendingGradient.colorB,opacity:root.pendingGradient.opacity,start:root.pendingGradient.start,end:root.pendingGradient.end}}:null
                active:layerHost.visible&&layerHost.opacity>0&&(images.count>0||marks.length>0||pending!==null||gradient!==null)
                sourceComponent:Canvas{
                    id:ink
                    objectName:root.objectPrefix+"StrokePaint_"+layerHost.modelData.id
                    anchors.fill:parent
                    renderTarget:Canvas.Image
                    property bool paintReady:false
                    property int paintRevision:0
                    property int renderedRevision:-1
                    function invalidatePaint(){paintRevision++;paintReady=false;requestPaint();}
                    Component.onCompleted:invalidatePaint()
                    onPainted:if(renderedRevision===paintRevision)paintReady=true
                    readonly property var marks:strokePaint.marks
                    readonly property var preview:strokePaint.pending
                    readonly property var gradientPreview:strokePaint.gradient
                    readonly property real scale:root.zoom
                    readonly property real panX:root.offsetX
                    readonly property real panY:root.offsetY
                    // A new document object can contain identical pixels;
                    // do not repaint untouched layers just because its JS
                    // array identity changed. Preview and committed marks
                    // share one exact visual recipe.
                    readonly property var paintMarks:marks.concat(preview?[preview]:[],gradientPreview?[gradientPreview]:[])
                    readonly property string paintSignature:JSON.stringify(paintMarks)
                    onPaintSignatureChanged:invalidatePaint()
                    onScaleChanged:invalidatePaint()
                    onPanXChanged:invalidatePaint()
                    onPanYChanged:invalidatePaint()
                    onWidthChanged:invalidatePaint()
                    onHeightChanged:invalidatePaint()
                    // Deterministic bounded scatter in document coordinates; same recipe
                    // renders in the viewport and navigator, including after reopen.
                    function spray(ctx,m){
                        const pts=m.points,span=m.width/2,first=pts[0];
                        let seed=(Math.imul(Math.round(first[0]*100),73856093)^Math.imul(Math.round(first[1]*100),19349663)^Math.imul(m.width,83492791))|0;
                        function rand(){seed=(Math.imul(seed,1664525)+1013904223)|0;return (seed>>>0)/4294967296;}
                        let total=0;for(let i=1;i<pts.length;i++)total+=Math.hypot(pts[i][0]-pts[i-1][0],pts[i][1]-pts[i-1][1]);
                        const spacing=Math.max(2,m.width*.22,total/512);
                        function stamp(px,py){
                            for(let j=0;j<8;j++){
                                const angle=rand()*Math.PI*2,distance=Math.sqrt(rand())*span;
                                const r=Math.max(.5,m.width*(.018+.035*rand()))*scale;
                                const x=(px+Math.cos(angle)*distance)*scale-panX,y=(py+Math.sin(angle)*distance)*scale-panY;
                                if(x+r<0||x-r>width||y+r<0||y-r>height)continue;
                                ctx.globalAlpha=m.opacity/100*.65;ctx.beginPath();ctx.arc(x,y,r,0,Math.PI*2);ctx.fill();
                            }
                        }
                        stamp(first[0],first[1]);let next=spacing,travel=0;
                        for(let i=1;i<pts.length;i++){
                            const a=pts[i-1],b=pts[i],len=Math.hypot(b[0]-a[0],b[1]-a[1]);if(len<=0)continue;
                            while(next<=travel+len){const t=(next-travel)/len;stamp(a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t);next+=spacing;}
                            travel+=len;
                        }
                    }
                    function stampBrush(ctx,m){
                        const p=m.stamp,plan=Stamp.plan(m.points,m.width,p);if(!plan)return;
                        const r=m.width*scale/2;ctx.save();ctx.globalCompositeOperation=m.erase?"destination-out":"source-over";ctx.globalAlpha=m.opacity/100*p.inkAlpha/255;ctx.fillStyle=m.color;
                        for(const s of plan){
                            const x=s.x*scale-panX,y=s.y*scale-panY;if(x+r<0||x-r>width||y+r<0||y-r>height)continue;
                            ctx.save();ctx.translate(x,y);ctx.rotate(s.angle);ctx.beginPath();
                            if(p.shape==="circle")ctx.arc(0,0,r,0,Math.PI*2);
                            else if(p.shape==="ring"){ctx.arc(0,0,r*.78,0,Math.PI*2);ctx.strokeStyle=m.color;ctx.lineWidth=r*.44;ctx.stroke();ctx.restore();continue;}
                            else if(p.shape==="cross"){const a=r*.28;const pts=[[-a,-r],[a,-r],[a,-a],[r,-a],[r,a],[a,a],[a,r],[-a,r],[-a,a],[-r,a],[-r,-a],[-a,-a]];for(let i=0;i<pts.length;i++){const q=pts[i];if(i===0)ctx.moveTo(q[0],q[1]);else ctx.lineTo(q[0],q[1]);}ctx.closePath();}
                            else{const count=p.shape==="star"?8:4;for(let i=0;i<count;i++){const angle=i*2*Math.PI/count-Math.PI/2,rr=p.shape==="star"&&i%2?r*.32:r;if(i===0)ctx.moveTo(Math.cos(angle)*rr,Math.sin(angle)*rr);else ctx.lineTo(Math.cos(angle)*rr,Math.sin(angle)*rr);}ctx.closePath();}
                            ctx.fill();ctx.restore();
                        }
                        ctx.restore();
                    }
                    function regionFill(ctx,m){
                        const p=m.paint;ctx.globalCompositeOperation=p.kind==="erase"?"destination-out":"source-over";ctx.globalAlpha=p.opacity/100;
                        if(p.kind==="erase")ctx.fillStyle="#000000";else if(p.kind==="solid")ctx.fillStyle=p.color;else{
                            const g=ctx.createLinearGradient(p.start[0]*scale-panX,p.start[1]*scale-panY,p.end[0]*scale-panX,p.end[1]*scale-panY);
                            function rgba(c){return "rgba("+parseInt(c.hex.slice(1,3),16)+","+parseInt(c.hex.slice(3,5),16)+","+parseInt(c.hex.slice(5,7),16)+","+(c.alpha/255)+")";}
                            g.addColorStop(0,rgba(p.colorA));g.addColorStop(1,rgba(p.colorB));ctx.fillStyle=g;
                        }
                        ctx.beginPath();for(const run of m.runs){const x=run.x*scale-panX,y=run.y*scale-panY,w=run.w*scale;if(x+w<0||x>width||y+scale<0||y>height)continue;ctx.rect(x,y,w,scale);}ctx.fill();
                    }
                    function figure(ctx,m){
                        const q=m.figure,pts=m.points;if(!q||pts.length<2)return;
                        const X=v=>v*scale-panX,Y=v=>v*scale-panY,first=pts[0],last=pts[pts.length-1];
                        const ax=X(first[0]),ay=Y(first[1]),bx=X(last[0]),by=Y(last[1]);
                        const cx=(ax+bx)/2,cy=(ay+by)/2,rx=Math.abs(bx-ax)/2,ry=Math.abs(by-ay)/2;
                        ctx.globalCompositeOperation="source-over";ctx.lineWidth=m.width*scale;ctx.lineCap="round";ctx.lineJoin="round";ctx.beginPath();
                        if(q.mode==="rectangle")ctx.rect(Math.min(ax,bx),Math.min(ay,by),rx*2,ry*2);
                        else if(q.mode==="ellipse"){
                            const k=.5522847498;ctx.moveTo(cx+rx,cy);ctx.bezierCurveTo(cx+rx,cy+k*ry,cx+k*rx,cy+ry,cx,cy+ry);ctx.bezierCurveTo(cx-k*rx,cy+ry,cx-rx,cy+k*ry,cx-rx,cy);ctx.bezierCurveTo(cx-rx,cy-k*ry,cx-k*rx,cy-ry,cx,cy-ry);ctx.bezierCurveTo(cx+k*rx,cy-ry,cx+rx,cy-k*ry,cx+rx,cy);ctx.closePath();
                        }else if(q.mode==="polygon"||q.mode==="star"){
                            const n=q.mode==="polygon"?q.sides:q.starPoints*2;
                            for(let i=0;i<n;i++){const a=-Math.PI/2+i*Math.PI*2/n,ratio=q.mode==="star"&&i%2?q.inner/100:1,x=cx+Math.cos(a)*rx*ratio,y=cy+Math.sin(a)*ry*ratio;if(i===0)ctx.moveTo(x,y);else ctx.lineTo(x,y);}ctx.closePath();
                        }else if(q.mode==="curve"||q.mode==="bezier"){
                            const dx=bx-ax,dy=by-ay;ctx.moveTo(ax,ay);
                            if(q.mode==="curve")ctx.quadraticCurveTo(cx-dy*q.bendA/100,cy+dx*q.bendA/100,bx,by);
                            else ctx.bezierCurveTo(ax+dx/3-dy*q.bendA/100,ay+dy/3+dx*q.bendA/100,ax+dx*2/3-dy*q.bendB/100,ay+dy*2/3+dx*q.bendB/100,bx,by);
                        }else{
                            ctx.moveTo(ax,ay);
                            if(q.mode==="polyline")for(let i=1;i<pts.length;i++)ctx.lineTo(X(pts[i][0]),Y(pts[i][1]));
                            else {for(let i=1;i<pts.length-1;i++){const a=pts[i],b=pts[i+1];ctx.quadraticCurveTo(X(a[0]),Y(a[1]),X((a[0]+b[0])/2),Y((a[1]+b[1])/2));}ctx.lineTo(bx,by);}
                        }
                        if(q.fill&&q.fillAlpha>0){ctx.globalAlpha=m.opacity/100*q.fillAlpha/255;ctx.fillStyle=q.fillHex;ctx.fill();}
                        if(m.erase||q.strokeAlpha>0){ctx.globalCompositeOperation=m.erase?"destination-out":"source-over";ctx.globalAlpha=m.opacity/100*(m.erase?1:q.strokeAlpha/255);ctx.strokeStyle=m.color;ctx.stroke();}
                    }
                    function textMark(ctx,m){
                        const x=m.x*scale-panX,y=m.y*scale-panY,w=m.width*scale,h=m.height*scale;
                        if(x+w<0||x>width||y+h<0||y>height||scale<=0)return;
                        ctx.save();ctx.globalCompositeOperation="source-over";ctx.translate(x,y);ctx.scale(scale,scale);
                        const bw=m.width,bh=m.height,isBubble=m.tool==="bubble",margin=isBubble?8:2,tail=isBubble?Math.min(12,bh*.2):0;
                        const bodyHeight=bh-tail;
                        function ink(c){return "rgba("+parseInt(c.hex.slice(1,3),16)+","+parseInt(c.hex.slice(3,5),16)+","+parseInt(c.hex.slice(5,7),16)+","+(c.alpha/255)+")";}
                        ctx.beginPath();ctx.rect(0,0,bw,bh);ctx.clip();
                        if(isBubble){
                            const r=Math.min(8,bw*.2,bodyHeight*.2),a=Math.min(bw*.22,18),b=Math.min(bw*.42,a+18);
                            ctx.beginPath();ctx.moveTo(r,1);ctx.lineTo(bw-r,1);ctx.quadraticCurveTo(bw-1,1,bw-1,r);
                            ctx.lineTo(bw-1,bodyHeight-r);ctx.quadraticCurveTo(bw-1,bodyHeight-1,bw-r,bodyHeight-1);
                            ctx.lineTo(b,bodyHeight-1);ctx.lineTo(Math.max(2,a-3),bh-2);ctx.lineTo(a,bodyHeight-1);ctx.lineTo(r,bodyHeight-1);
                            ctx.quadraticCurveTo(1,bodyHeight-1,1,bodyHeight-r);ctx.lineTo(1,r);ctx.quadraticCurveTo(1,1,r,1);ctx.closePath();
                            ctx.globalAlpha=m.opacity/100;ctx.fillStyle=ink(m.fill);ctx.fill();ctx.strokeStyle=ink(m.ink);ctx.lineWidth=1.5;ctx.stroke();
                        }
                        ctx.beginPath();ctx.rect(margin,margin,Math.max(0,bw-margin*2),Math.max(0,bodyHeight-margin*2));ctx.clip();
                        ctx.globalAlpha=m.opacity/100;ctx.fillStyle=ink(m.ink);ctx.font=m.size+"px sans-serif";ctx.textBaseline="top";ctx.textAlign=m.align;
                        const lineHeight=m.size*1.2,maxWidth=Math.max(1,bw-margin*2);
                        const rows=TextPolicy.wrap(ctx,m.text,maxWidth,Math.max(1,Math.min(64,Math.ceil((bodyHeight-margin*2)/lineHeight))));
                        const tx=m.align==="center"?bw/2:m.align==="right"?bw-margin:margin;
                        for(let i=0;i<rows.length;i++)ctx.fillText(rows[i],tx,margin+i*lineHeight);
                        ctx.restore();
                    }
                    function rasterCut(ctx,m){
                        ctx.save();ctx.globalCompositeOperation="destination-out";ctx.globalAlpha=1;ctx.fillStyle="#000000";ctx.beginPath();
                        for(const run of m.runs){const x=run.x*scale-panX,y=run.y*scale-panY,w=run.w*scale;if(x+w<0||x>width||y+scale<0||y>height)continue;ctx.rect(x,y,w,scale);}
                        ctx.fill();ctx.restore();
                    }
                    // A sparse inverse mask. Clear only the projected viewport
                    // complement, grouping untouched rows into whole bands.
                    // No iteration or allocation proportional to page dimensions.
                    function rasterKeep(ctx,m){
                        ctx.save();ctx.globalCompositeOperation="destination-out";ctx.globalAlpha=1;ctx.fillStyle="#000";ctx.beginPath();
                        function rect(x0,y0,x1,y1){x0=Math.max(0,x0);y0=Math.max(0,y0);x1=Math.min(width,x1);y1=Math.min(height,y1);if(x1>x0&&y1>y0)ctx.rect(x0,y0,x1-x0,y1-y0);}
                        let lastBottom=0,index=0;
                        while(index<m.runs.length){
                            const row=m.runs[index].y,top=row*scale-panY,bottom=top+scale;
                            rect(0,lastBottom,width,top);let end=0;
                            while(index<m.runs.length&&m.runs[index].y===row){
                                const r=m.runs[index++],left=r.x*scale-panX,right=left+r.w*scale;
                                rect(end,top,left,bottom);end=Math.max(end,right);
                            }
                            rect(end,top,width,bottom);lastBottom=Math.max(lastBottom,bottom);
                        }
                        rect(0,lastBottom,width,height);ctx.fill();ctx.restore();
                    }
                    function rasterPatch(ctx,m){
                        ctx.save();ctx.globalCompositeOperation="source-over";ctx.globalAlpha=1;
                        for(const run of m.runs){
                            const x=(m.x+run[0])*scale-panX,y=(m.y+run[1])*scale-panY,w=run[2]*scale;
                            if(x+w<0||x>width||y+scale<0||y>height)continue;
                            ctx.fillStyle="rgba("+run[3]+","+run[4]+","+run[5]+","+(run[6]/255)+")";ctx.fillRect(x,y,w,scale);
                        }
                        ctx.restore();
                    }
                    function mark(ctx,m){
                        ctx.save();
                        if(m?.clip){ctx.beginPath();for(const r of m.clip.runs){const x=r.x*scale-panX,y=r.y*scale-panY,w=r.w*scale;if(x+w<0||x>width||y+scale<0||y>height)continue;ctx.rect(x,y,w,scale);}ctx.clip();}
                        paintMark(ctx,m);ctx.restore();
                    }
                    function pixelBrush(ctx,m){
                        const runs=Pixel.runs(Array.from(m.points,p=>[Number(p[0]),Number(p[1])]),Number(m.width));if(!runs)return;ctx.globalCompositeOperation=m.erase?"destination-out":"source-over";ctx.globalAlpha=m.opacity/100;ctx.fillStyle=m.color;
                        for(const q of runs){const x=Math.round(q.x*scale-panX),y=Math.round(q.y*scale-panY),xx=Math.round((q.x+q.w)*scale-panX),yy=Math.round((q.y+1)*scale-panY);if(xx<=x||yy<=y||xx<=0||x>=width||yy<=0||y>=height)continue;ctx.fillRect(x,y,xx-x,yy-y);}
                    }
                    function paintMark(ctx,m){
                        if(m?.kind==="raster-cut"){rasterCut(ctx,m);return;}
                        if(m?.kind==="raster-keep"){rasterKeep(ctx,m);return;}
                        if(m?.kind==="raster-patch"){rasterPatch(ctx,m);return;}
                        if(m?.kind==="text"){textMark(ctx,m);return;}
                        if(m?.tool==="figure"){figure(ctx,m);return;}
                        if(m?.tool==="pixel"){pixelBrush(ctx,m);return;}
                        if(m?.tool==="brush"&&m.brush){const pts=Array.from(m.points,p=>[Number(p[0]),Number(p[1])]);ctx.globalCompositeOperation=m.erase?"destination-out":"source-over";ctx.fillStyle=m.color;Brush.render(pts,Number(m.width),{hardness:Number(m.brush.hardness),density:Number(m.brush.density)},scale,panX,panY,width,height,(x,y,w,h,alpha)=>{ctx.globalAlpha=m.opacity/100*alpha/255;ctx.fillRect(x,y,w,h);});return;}
                        if(m?.kind==="region-fill"){regionFill(ctx,m);return;}
                        if(!m?.points?.length||scale<=0)return;
                        const radius=m.width*scale/2;
                        // Reject marks outside this clipped viewport; no document-size bitmap.
                        let left=Infinity,right=-Infinity,top=Infinity,bottom=-Infinity;
                        for(const p of m.points){const x=p[0]*scale-panX,y=p[1]*scale-panY;left=Math.min(left,x);right=Math.max(right,x);top=Math.min(top,y);bottom=Math.max(bottom,y);}
                        const pad=m.tool==="stamp"?radius*(1+m.stamp.scatter/100):radius;
                        if(right+pad<0||left-pad>width||bottom+pad<0||top-pad>height)return;
                        const tool=m.tool??"pencil";
                        if(tool==="stamp"){stampBrush(ctx,m);return;}
                        if(tool==="spray"){ctx.globalCompositeOperation=m.erase?"destination-out":"source-over";ctx.fillStyle=m.color;spray(ctx,m);return;}
                        ctx.globalCompositeOperation=tool==="eraser"||m.erase?"destination-out":"source-over";
                        ctx.strokeStyle=m.color;ctx.fillStyle=m.color;
                        function band(fraction,alpha){
                            ctx.globalAlpha=alpha;
                            const r=radius*fraction;ctx.lineWidth=m.width*scale*fraction;
                            ctx.lineCap=tool==="pen"?"square":"round";ctx.lineJoin="round";
                            ctx.beginPath();const first=m.points[0],x=first[0]*scale-panX,y=first[1]*scale-panY;
                            if(m.points.length===1){ctx.arc(x,y,r,0,Math.PI*2);ctx.fill();}
                            else{ctx.moveTo(x,y);for(let i=1;i<m.points.length;i++)ctx.lineTo(m.points[i][0]*scale-panX,m.points[i][1]*scale-panY);ctx.stroke();}
                        }
                        const alpha=m.opacity/100;
                        if(tool==="brush"){
                            band(1,alpha*.16);band(.80,alpha*.22);band(.60,alpha*.30);
                            const prior=1-(1-alpha*.16)*(1-alpha*.22)*(1-alpha*.30);
                            band(.42,(alpha-prior)/(1-prior));
                        } else band(1,alpha);
                        ctx.globalCompositeOperation="source-over";
                    }
                    onPaint:{
                        // Keep last complete pixels while a replacement source
                        // decodes. No cleared backing store is published.
                        if(!layerHost.imagesReady)return;
                        const ctx=getContext("2d");ctx.clearRect(0,0,width,height);
                        ctx.globalCompositeOperation="source-over";ctx.globalAlpha=1;
                        for(let i=0;i<images.count;i++){const item=images.itemAt(i),m=item.modelData;ctx.drawImage(item,-panX,-panY,m.width*scale,m.height*scale);}
                        for(const m of paintMarks)mark(ctx,m);
                        ctx.globalAlpha=1;renderedRevision=paintRevision;
                    }
                }
            }
        }
    }
}
