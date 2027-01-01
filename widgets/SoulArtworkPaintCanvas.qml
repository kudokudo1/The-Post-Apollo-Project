import "SoulHalftonePolicy.js" as Tone
import "SoulProtectAlphaPolicy.js" as Alpha
import "SoulCoverageLayerPolicy.js" as Coverage
import QtQuick
import "SoulTextPolicy.js" as TextPolicy
import "SoulStampBrushPolicy.js" as Stamp
import "SoulPixelBrushPolicy.js" as Pixel
import "SoulBrushDabPolicy.js" as Brush
import "SoulPressureStroke.js" as Pressure
import "SoulLogicalStrokePolicy.js" as Logical
import "SoulRasterEraserPolicy.js" as RasterEraser
import "SoulLayerStylePolicy.js" as Style
import "SoulFillLayerPolicy.js" as FillPaint
import "SoulLayerOutlinePolicy.js" as Outline

// The same native artwork renderer owns both artwork and grayscale mask strokes.
Canvas{
    id:ink
    renderTarget:Canvas.Image
    property bool paintReady:false
    property int paintRevision:0
    property int renderedRevision:-1
    function invalidatePaint(){paintRevision++;paintReady=false;requestPaint();}
    Component.onCompleted:invalidatePaint()
    onPainted:if(renderedRevision===paintRevision)paintReady=true
    property var marks:[]
    property var preview:null
    property var queuedPreview:[]
    property var gradientPreview:null
    property real scale:1
    property real panX:0
    property real panY:0
    property bool imagesReady:true
    property var imageRepeater:null
    property var fileObjectGeometry:null
    onFileObjectGeometryChanged:invalidatePaint()
    property bool maskMode:false
    property bool maskOverlay:false
    onMaskOverlayChanged:invalidatePaint()
    property var maskBasis:null
    onMaskBasisChanged:invalidatePaint()
    property var layerStyle:null
    property int layerFill:100
    onLayerFillChanged:invalidatePaint()
    property real styleBoardWidth:0
    property real styleBoardHeight:0
    property string styleFailure:""
    onStyleBoardWidthChanged:invalidatePaint()
    onStyleBoardHeightChanged:invalidatePaint()
    readonly property string styleSignature:JSON.stringify(layerStyle)
    onStyleSignatureChanged:invalidatePaint()
    property string coverageType:""
    property string coverageTint:"#000000"
    property var halftoneRecipe:null
    property bool rawCoverage:false
    readonly property string halftoneSignature:JSON.stringify(halftoneRecipe)
    onHalftoneSignatureChanged:invalidatePaint()
    onRawCoverageChanged:invalidatePaint()
    onCoverageTypeChanged:invalidatePaint()
    onCoverageTintChanged:invalidatePaint()
    onMaskModeChanged:invalidatePaint()
    onImagesReadyChanged:invalidatePaint()
    // A new document object can contain identical pixels;
    // do not repaint untouched layers just because its JS
    // array identity changed. Preview and committed marks
    // share one exact visual recipe.
    readonly property var paintMarks:marks.concat(preview?[preview]:[],queuedPreview,gradientPreview?[gradientPreview]:[])
    readonly property string paintSignature:JSON.stringify(paintMarks)
    onPaintSignatureChanged:invalidatePaint()
    onScaleChanged:invalidatePaint()
    onPanXChanged:invalidatePaint()
    onPanYChanged:invalidatePaint()
    onWidthChanged:invalidatePaint()
    onHeightChanged:invalidatePaint()
    // Deterministic bounded scatter in document coordinates; same recipe
    // renders in the viewport and navigator, including after reopen.
    function logicalClip(){return [Math.floor(panX/scale),Math.floor(panY/scale),Math.ceil((panX+width)/scale),Math.ceil((panY+height)/scale)];}
    function gridRect(ctx,x,y,w,h=1){
        const xx=Math.round(x*scale-panX),yy=Math.round(y*scale-panY),right=Math.round((x+w)*scale-panX),bottom=Math.round((y+h)*scale-panY);
        if(right>xx&&bottom>yy&&right>0&&bottom>0&&xx<width&&yy<height)ctx.fillRect(xx,yy,right-xx,bottom-yy);
    }
    function gridRuns(ctx,runs){if(!runs)return;for(const q of runs)gridRect(ctx,q.x,q.y,q.w);}
    function hardBand(ctx,m,fraction,alpha,tool){
        ctx.globalAlpha=alpha;
        gridRuns(ctx,Logical.runs(m.points,m.width*fraction,logicalClip(),tool==="pen"?"square":"round"));
    }
    function hardStamp(ctx,m,plan){
        const r=m.width/2,p=m.stamp,clip=logicalClip();
        for(const stamp of plan){
            if(p.shape==="circle"){gridRuns(ctx,Logical.ring(stamp.x,stamp.y,r,0,clip));continue;}
            if(p.shape==="ring"){gridRuns(ctx,Logical.ring(stamp.x,stamp.y,r,r*.56,clip));continue;}
            let pts=[];
            if(p.shape==="cross"){const a=r*.28;pts=[[-a,-r],[a,-r],[a,-a],[r,-a],[r,a],[a,a],[a,r],[-a,r],[-a,a],[-r,a],[-r,-a],[-a,-a]];}
            else {const count=p.shape==="star"?8:4;for(let i=0;i<count;i++){const angle=i*2*Math.PI/count-Math.PI/2,rr=p.shape==="star"&&i%2?r*.32:r;pts.push([Math.cos(angle)*rr,Math.sin(angle)*rr]);}}
            const ca=Math.cos(stamp.angle),sa=Math.sin(stamp.angle);
            gridRuns(ctx,Logical.polygon(pts.map(q=>[stamp.x+q[0]*ca-q[1]*sa,stamp.y+q[0]*sa+q[1]*ca]),clip));
        }
    }
    function spray(ctx,m){
        const pts=m.points,span=m.width/2,first=pts[0];
        let seed=(Math.imul(Math.round(first[0]*100),73856093)^Math.imul(Math.round(first[1]*100),19349663)^Math.imul(m.width,83492791))|0;
        function rand(){seed=(Math.imul(seed,1664525)+1013904223)|0;return (seed>>>0)/4294967296;}
        let total=0;for(let i=1;i<pts.length;i++)total+=Math.hypot(pts[i][0]-pts[i-1][0],pts[i][1]-pts[i-1][1]);
        const spacing=Math.max(2,m.width*.22,total/512);
        function stamp(px,py){
            for(let j=0;j<8;j++){
                const angle=rand()*Math.PI*2,distance=Math.sqrt(rand())*span;
                const lr=Math.max(.5,m.width*(.018+.035*rand())),r=lr*scale;
                const lx=px+Math.cos(angle)*distance,ly=py+Math.sin(angle)*distance,x=lx*scale-panX,y=ly*scale-panY;
                if(x+r<0||x-r>width||y+r<0||y-r>height)continue;
                ctx.globalAlpha=m.opacity/100*.65;if(m.antialias===false){gridRuns(ctx,Logical.ring(lx,ly,lr,0,logicalClip()));continue;}ctx.beginPath();ctx.arc(x,y,r,0,Math.PI*2);ctx.fill();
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
        const r=m.width*scale/2;ctx.save();ctx.globalCompositeOperation=Alpha.paintOp(m,m.erase?"destination-out":"source-over");ctx.globalAlpha=m.opacity/100*p.inkAlpha/255;ctx.fillStyle=m.color;
        if(m.antialias===false){hardStamp(ctx,m,plan);ctx.restore();return;}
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
        const p=m.paint;ctx.globalCompositeOperation=Alpha.paintOp(m,p.kind==="erase"?"destination-out":"source-over");ctx.globalAlpha=p.opacity/100;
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
        ctx.globalCompositeOperation=Alpha.paintOp(m,"source-over");ctx.lineWidth=m.width*scale;ctx.lineCap="round";ctx.lineJoin="round";
        function contour(){ctx.beginPath();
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
        }
        contour();
        if(q.fill&&q.fillAlpha>0){
            if(q.fillRecipe){
                ctx.save();ctx.clip();
                FillPaint.paint(ctx,q.fillRecipe,Math.min(first[0],last[0]),Math.min(first[1],last[1]),Math.abs(last[0]-first[0]),Math.abs(last[1]-first[1]),scale,panX,panY,width,height,m.opacity/100*q.fillAlpha/255,Alpha.paintOp(m,"source-over"));
                ctx.restore();contour();
            }else{ctx.globalAlpha=m.opacity/100*q.fillAlpha/255;ctx.fillStyle=q.fillHex;ctx.fill();}
        }
        if(m.erase||q.strokeAlpha>0){ctx.globalCompositeOperation=Alpha.paintOp(m,m.erase?"destination-out":"source-over");ctx.globalAlpha=m.opacity/100*(m.erase?1:q.strokeAlpha/255);ctx.strokeStyle=m.color;ctx.stroke();}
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
        ctx.globalAlpha=m.opacity/100;ctx.fillStyle=ink(m.ink);ctx.font=TextPolicy.canvasFont(m.size,m.typography);ctx.textBaseline="top";ctx.textAlign=m.align;
        const t=m.typography,lineHeight=m.size*(t?.lineHeight??120)/100,maxWidth=Math.max(1,bw-margin*2),tracking=t?.tracking??0;
        const maxLines=Math.max(1,Math.min(512,Math.ceil((bodyHeight-margin*2)/lineHeight)));
        const rows=t?.layout==="point"?m.text.split("\n").slice(0,maxLines):TextPolicy.wrap(ctx,m.text,maxWidth,t?maxLines:Math.min(64,maxLines),tracking);
        const tx=m.align==="center"?bw/2:m.align==="right"?bw-margin:margin;
        for(let i=0;i<rows.length;i++)TextPolicy.paintLine(ctx,rows[i],tx,margin+i*lineHeight,m.align,tracking);
        ctx.restore();
    }
    function rasterCut(ctx,m){
        ctx.save();ctx.globalCompositeOperation="destination-out";ctx.globalAlpha=1;ctx.fillStyle="#000000";
        for(const run of m.runs){const x=Math.round(run.x*scale-panX),y=Math.round(run.y*scale-panY),xx=Math.round((run.x+run.w)*scale-panX),yy=Math.round((run.y+1)*scale-panY);if(xx<=x||yy<=y||xx<=0||x>=width||yy<=0||y>=height)continue;ctx.fillRect(x,y,xx-x,yy-y);}
        ctx.restore();
    }
    // A sparse inverse mask. Clear only the projected viewport
    // complement, grouping untouched rows into whole bands.
    // No iteration or allocation proportional to page dimensions.
    function rasterKeep(ctx,m){
        ctx.save();ctx.globalCompositeOperation="destination-out";ctx.globalAlpha=1;ctx.fillStyle="#000";
        function rect(x0,y0,x1,y1){x0=Math.max(0,Math.round(x0));y0=Math.max(0,Math.round(y0));x1=Math.min(width,Math.round(x1));y1=Math.min(height,Math.round(y1));if(x1>x0&&y1>y0)ctx.fillRect(x0,y0,x1-x0,y1-y0); }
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
        rect(0,lastBottom,width,height);ctx.restore();
    }
    function rasterPatch(ctx,m){
        ctx.save();ctx.globalCompositeOperation="source-over";ctx.globalAlpha=1;
        for(const run of m.runs){
            const x=Math.round((m.x+run[0])*scale-panX),y=Math.round((m.y+run[1])*scale-panY),xx=Math.round((m.x+run[0]+run[2])*scale-panX),yy=Math.round((m.y+run[1]+1)*scale-panY);
            if(xx<=x||yy<=y||xx<=0||x>=width||yy<=0||y>=height)continue;
            const tint=Coverage.active(coverageType)?coverageTint:null;
            ctx.fillStyle=tint?"rgba("+parseInt(tint.slice(1,3),16)+","+parseInt(tint.slice(3,5),16)+","+parseInt(tint.slice(5,7),16)+","+(run[6]/255)+")":"rgba("+run[3]+","+run[4]+","+run[5]+","+(run[6]/255)+")";ctx.fillRect(x,y,xx-x,yy-y);
        }
        ctx.restore();
    }
    function mark(ctx,m){
        ctx.save();
        if(m?.clip){ctx.beginPath();for(const r of m.clip.runs){const x=Math.round(r.x*scale-panX),y=Math.round(r.y*scale-panY),xx=Math.round((r.x+r.w)*scale-panX),yy=Math.round((r.y+1)*scale-panY);if(xx<=x||yy<=y||xx<=0||x>=width||yy<=0||y>=height)continue;ctx.rect(x,y,xx-x,yy-y);}ctx.clip();}
        paintMark(ctx,Coverage.active(coverageType)?Coverage.transient(m,coverageTint):m);ctx.restore();
    }
    function pixelBrush(ctx,m){
        const points=Array.from(m.points,p=>[Number(p[0]),Number(p[1])]),runs=m.softEdge===true?Pixel.softRuns(points,Number(m.width)):Pixel.runs(points,Number(m.width));if(!runs)return;ctx.globalCompositeOperation=Alpha.paintOp(m,m.erase?"destination-out":"source-over");ctx.globalAlpha=m.opacity/100;ctx.fillStyle=m.color;
        for(const q of runs){if(m.softEdge===true)ctx.globalAlpha=m.opacity/100*q.alpha/255;const x=Math.round(q.x*scale-panX),y=Math.round(q.y*scale-panY),xx=Math.round((q.x+q.w)*scale-panX),yy=Math.round((q.y+1)*scale-panY);if(xx<=x||yy<=y||xx<=0||x>=width||yy<=0||y>=height)continue;ctx.fillRect(x,y,xx-x,yy-y);}
    }
    // Fixed outer feather for tools without their own radial hardness.
    // Each nested union contributes only the extra desired coverage, so
    // the inner core reaches exactly the requested stroke opacity.
    function softBands(opacity,paint){
        const bands=[[1,.08],[.92,.20],[.84,.42],[.76,.68],[.68,.90],[.60,1]];
        let prior=0;for(const q of bands){const target=opacity*q[1],alpha=prior>=1?0:(target-prior)/(1-prior);if(alpha>0)paint(q[0],alpha);prior=target;}
    }
    function gridEraser(ctx,m){
        const pts=Array.from(m.points,p=>[Number(p[0]),Number(p[1])]),x0=Math.floor(panX/scale),y0=Math.floor(panY/scale),x1=Math.ceil((panX+width)/scale),y1=Math.ceil((panY+height)/scale);
        if(m.softEdge===true){ctx.globalCompositeOperation="destination-out";ctx.fillStyle="#000000";softBands(m.opacity/100,(fraction,alpha)=>hardBand(ctx,m,fraction,alpha,"eraser"));return;}
        const runs=RasterEraser.runs(pts,Number(m.width),x0,y0,x1,y1);if(!runs)return;
        ctx.globalCompositeOperation="destination-out";ctx.globalAlpha=m.opacity/100;ctx.fillStyle="#000000";
        for(const q of runs){const x=Math.round(q.x*scale-panX),y=Math.round(q.y*scale-panY),xx=Math.round((q.x+q.w)*scale-panX),yy=Math.round((q.y+1)*scale-panY);if(xx<=x||yy<=y||xx<=0||x>=width||yy<=0||y>=height)continue;ctx.fillRect(x,y,xx-x,yy-y);}
    }
    function paintMark(ctx,m){
        if(m?.kind==="fill-layer"){if(!FillPaint.paint(ctx,m.recipe,0,0,styleBoardWidth,styleBoardHeight,scale,panX,panY,width,height))styleFailure="INVALID FILL PAINT";return;}
        if(m?.kind==="raster-cut"){rasterCut(ctx,m);return;}
        if(m?.kind==="raster-keep"){rasterKeep(ctx,m);return;}
        if(m?.kind==="raster-patch"){rasterPatch(ctx,m);return;}
        if(m?.kind==="text"){textMark(ctx,m);return;}
        if(m?.pressure){
            ctx.globalCompositeOperation=Alpha.paintOp(m,!maskMode&&(m.tool==="eraser"||m.erase)?"destination-out":"source-over");ctx.fillStyle=m.color;
            const hard=m.antialias===false||m.gridEraser===true,c=logicalClip();
            if(hard)Pressure.render(m,1,c[0],c[1],c[2]-c[0],c[3]-c[1],(x,y,w,h,a)=>{ctx.globalAlpha=m.opacity/100*a/255;gridRect(ctx,x+c[0],y+c[1],w,h);},true);
            else Pressure.render(m,scale,panX,panY,width,height,(x,y,w,h,a)=>{ctx.globalAlpha=m.opacity/100*a/255;ctx.fillRect(x,y,w,h);});return;
        }
        if(m?.tool==="figure"){figure(ctx,m);return;}
        if(m?.tool==="pixel"){pixelBrush(ctx,m);return;}
        if(m?.tool==="eraser"&&m.gridEraser){gridEraser(ctx,m);return;}
        if(m?.tool==="brush"&&(m.brush||m.softEdge===false)){
            const pts=Array.from(m.points,p=>[Number(p[0]),Number(p[1])]),recipe={hardness:m.softEdge===false?4:Number(m.brush.hardness),density:Number(m.brush?.density??100)};
            ctx.globalCompositeOperation=Alpha.paintOp(m,m.erase?"destination-out":"source-over");ctx.fillStyle=m.color;
            if(m.antialias===false){
                const c=logicalClip();Brush.render(pts,Number(m.width),recipe,1,c[0],c[1],c[2]-c[0],c[3]-c[1],(x,y,w,h,a)=>{ctx.globalAlpha=m.opacity/100*a/255;gridRect(ctx,x+c[0],y+c[1],w,h);},true);
            }else Brush.render(pts,Number(m.width),recipe,scale,panX,panY,width,height,(x,y,w,h,a)=>{ctx.globalAlpha=m.opacity/100*a/255;ctx.fillRect(x,y,w,h);});return;
        }
        if(m?.kind==="region-fill"){regionFill(ctx,m);return;}
        if(!m?.points?.length||scale<=0)return;
        const radius=m.width*scale/2;
        // Reject marks outside this clipped viewport; no document-size bitmap.
        let left=Infinity,right=-Infinity,top=Infinity,bottom=-Infinity;
        for(const p of m.points){const x=p[0]*scale-panX,y=p[1]*scale-panY;left=Math.min(left,x);right=Math.max(right,x);top=Math.min(top,y);bottom=Math.max(bottom,y);}
        const pad=m.tool==="stamp"?radius*((m.antialias===false?1.04:1)+m.stamp.scatter/100):m.antialias===false&&m.tool==="pen"?radius*Math.SQRT2:m.tool==="spray"?radius*1.12:radius;
        if(right+pad<0||left-pad>width||bottom+pad<0||top-pad>height)return;
        const tool=m.tool??"pencil";
        if(tool==="stamp"){stampBrush(ctx,m);return;}
        if(tool==="spray"){ctx.globalCompositeOperation=Alpha.paintOp(m,m.erase?"destination-out":"source-over");ctx.fillStyle=m.color;spray(ctx,m);return;}
        ctx.globalCompositeOperation=Alpha.paintOp(m,!maskMode&&(tool==="eraser"||m.erase)?"destination-out":"source-over");
        ctx.strokeStyle=m.color;ctx.fillStyle=m.color;
        function band(fraction,alpha){
            if(m.antialias===false){hardBand(ctx,m,fraction,alpha,tool);return;}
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
        } else if(m.softEdge===true&&["pen","pencil","eraser"].includes(tool))softBands(alpha,band);
        else band(1,alpha);
        ctx.globalCompositeOperation="source-over";
    }
    onPaint:{
        // Keep last complete pixels while a replacement source
        // decodes. No cleared backing store is published.
        if(!imagesReady)return;
        const ctx=getContext("2d");ctx.clearRect(0,0,width,height);
        ctx.globalCompositeOperation="source-over";ctx.globalAlpha=1;
        if(maskMode){
            const base=maskBasis?.version===2?maskBasis.base:255;
            ctx.fillStyle=base===0?"#000000":"#ffffff";ctx.fillRect(0,0,width,height);
            if(maskBasis?.version===2&&maskBasis.region){
                ctx.fillStyle=base===0?"#ffffff":"#000000";
                for(const r of maskBasis.region.runs){
                    const x=r.x*scale-panX,y=r.y*scale-panY,w=r.w*scale;
                    if(x<width&&y<height&&x+w>0&&y+scale>0)ctx.fillRect(x,y,w,scale);
                }
            }
        }
        if(imageRepeater)for(let i=0;i<imageRepeater.count;i++){const item=imageRepeater.itemAt(i),m=item.modelData;const o=fileObjectGeometry;
            if(o){const w=o.width*scale,h=o.height*scale,x=o.x*scale-panX,y=o.y*scale-panY;ctx.save();ctx.translate(x+w/2,y+h/2);ctx.rotate((o.angle??0)*Math.PI/180);ctx.scale(o.flipX?-1:1,o.flipY?-1:1);ctx.drawImage(item,-w/2,-h/2,w,h);ctx.restore();}
            else ctx.drawImage(item,(m.x??0)*scale-panX,(m.y??0)*scale-panY,m.width*scale,m.height*scale);}
        for(const m of paintMarks)mark(ctx,m);
        if(maskMode&&maskOverlay){
            const w=Math.floor(width),h=Math.floor(height);if(w>0&&h>0&&w*h<=4194304){
                const data=ctx.getImageData(0,0,w,h).data;ctx.clearRect(0,0,w,h);ctx.globalCompositeOperation="source-over";ctx.fillStyle="#ff168a";
                // Overlay only: coalesce coverage into 16 visual alpha steps.
                // Original grayscale source remains unchanged in export and masks.
                for(let y=0;y<h;y++){let begin=0,prior=0;for(let x=0;x<=w;x++){const a=x<w?Math.round((255-data[(y*w+x)*4])*15/255):0;if(a!==prior){if(prior){ctx.globalAlpha=prior/15*.38;ctx.fillRect(begin,y,x-begin,1);}begin=x;prior=a;}}}
                ctx.globalAlpha=1;
            }else ctx.clearRect(0,0,width,height);
            renderedRevision=paintRevision;return;
        }
        if(coverageType==="coverage1"&&paintMarks.some(m=>m.kind==="stroke"||m.kind==="region-fill")){
            const w=Math.floor(width),h=Math.floor(height);if(w>0&&h>0&&w*h<=4194304){const data=ctx.getImageData(0,0,w,h).data;ctx.globalCompositeOperation="source-over";ctx.globalAlpha=1;ctx.clearRect(0,0,w,h);ctx.fillStyle=coverageTint;for(let y=0;y<h;y++){let start=-1;for(let x=0;x<=w;x++){const on=x<w&&data[(y*w+x)*4+3]>=128;if(on&&start<0)start=x;else if(!on&&start>=0){ctx.fillRect(start,y,x-start,1);start=-1;}}}}
        }
        if(!maskMode&&coverageType==="halftone"&&!rawCoverage&&!Tone.paint(ctx,width,height,scale,panX,panY,coverageTint,halftoneRecipe)){ctx.clearRect(0,0,width,height);styleFailure="HALFTONE RENDER LIMIT";paintReady=false;return;}
        if(!maskMode&&Style.spatialActive(layerStyle)){
            // Expanded render may extend beyond the actual document. Supply
            // true transparent boundary pixels, not off-board stroke marks.
            const left=Math.max(0,-panX),top=Math.max(0,-panY),right=Math.min(width,styleBoardWidth*scale-panX),bottom=Math.min(height,styleBoardHeight*scale-panY);
            ctx.save();ctx.globalCompositeOperation="source-over";ctx.globalAlpha=1;
            if(left>0)ctx.clearRect(0,0,left,height);if(top>0)ctx.clearRect(0,0,width,top);
            if(right<width)ctx.clearRect(Math.max(0,right),0,width-Math.max(0,right),height);
            if(bottom<height)ctx.clearRect(0,Math.max(0,bottom),width,height-Math.max(0,bottom));ctx.restore();
        }
        if(!maskMode&&!Style.paint(ctx,layerStyle,width,height,scale,Outline,layerFill,Tone,panX,panY)){styleFailure="LAYER STYLE RENDER LIMIT";paintReady=false;return;}
        styleFailure="";
        ctx.globalAlpha=1;renderedRevision=paintRevision;
    }
}
